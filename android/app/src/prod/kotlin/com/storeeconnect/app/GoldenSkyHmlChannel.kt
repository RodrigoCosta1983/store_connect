package com.storeeconnect.app

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import com.android.print.sdk.PrinterConstants
import com.android.print.sdk.PrinterInstance
import com.android.print.sdk.bluetooth.BluetoothPort
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs

/** HML only. One explicit send, no reconnect or replay. */
@SuppressLint("MissingPermission")
class GoldenSkyHmlChannel(private val activity: MainActivity, engine: FlutterEngine) :
    GoldenSkyDelegate, MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "store_connect/goldensky_hml")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val prefs = activity.getSharedPreferences("goldensky_hml", 0)
    private var permissionResult: MethodChannel.Result? = null
    private var active: Session? = null
    private var closed = false
    private var scope: String? = null
    private fun key(name: String) = "$scope.$name"
    private fun selectedAddress() = prefs.getString(key("address"), null)
    private var state = "disconnected"
    private val requestCode = 47183
    private class Session(val connectResult: MethodChannel.Result) {
        val cancelled = AtomicBoolean(false)
        var printer: PrinterInstance? = null
        var connecting = true
        var sending = false
        var timeout: Runnable? = null
    }
    init { channel.setMethodCallHandler(this) }

    private fun permitted() = Build.VERSION.SDK_INT < 31 ||
        (activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED &&
         activity.checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED)
    private fun adapter(): BluetoothAdapter? =
        activity.getSystemService(android.bluetooth.BluetoothManager::class.java)?.adapter

    private fun devices(result: MethodChannel.Result) {
        try {
            val bt = adapter()
            if (bt == null || !bt.isEnabled) {
                result.error("BLUETOOTH_OFF", "Ative o Bluetooth e pareie a impressora nas configurações.", null)
                return
            }
            val selected = selectedAddress()
            result.success(bt.bondedDevices.sortedBy { it.name ?: it.address }.map {
                mapOf("name" to (it.name ?: "Impressora pareada"), "address" to it.address,
                    "selected" to (it.address == selected))
            })
        } catch (_: Exception) {
            result.error("BLUETOOTH", "Não foi possível consultar as impressoras.", null)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (closed || BuildConfig.FLAVOR != "prod") {
            result.error("DISABLED", "Impressão indisponível.", null); return
        }
        val requestedScope = call.argument<String>("scope")
        if (requestedScope == null || !requestedScope.matches(Regex("[A-Za-z0-9_-]{1,512}"))) {
            result.error("SCOPE", "Sessão de impressão indisponível.", null); return
        }
        if (scope != requestedScope) {
            if (active?.sending == true || permissionResult != null) {
                result.error("BUSY", "Operação Bluetooth em andamento.", null); return
            }
            active?.let { endConnection(it, "disconnected", "Sessão de impressão alterada.") }
            state = "disconnected"
            scope = requestedScope
            // HML 70 had one device-wide selection and no account metadata.
            prefs.getString("address", null)?.let { legacy ->
                prefs.edit().remove("address")
                    .putString(key("address"), legacy)
                    .putString(key("method"), "bluetooth").apply()
            }
        }
        when (call.method) {
            "configure" -> {
                val alias = call.argument<String>("alias")?.trim()
                val method = call.argument<String>("method")
                val format = call.argument<String>("format")
                if (alias == null || alias.length > 60 ||
                    method !in setOf("conventional", "bluetooth") ||
                    format !in setOf("mm50x30", "mm40x30", "mm60x30", "mm70x30")) {
                    result.error("INPUT", "Preferências inválidas.", null); return
                }
                prefs.edit().putString(key("alias"), alias)
                    .putString(key("method"), method).putString(key("format"), format).apply()
                result.success(null)
            }
            "devices" -> {
                if (!permitted()) {
                    if (permissionResult != null) { result.error("BUSY", "Permissão em andamento.", null); return }
                    permissionResult = result
                    // The SDK calls cancelDiscovery() before RFCOMM connection.
                    activity.requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT, Manifest.permission.BLUETOOTH_SCAN), requestCode)
                } else devices(result)
            }
            "select" -> {
                try {
                    val address = call.argument<String>("address")
                    if (!permitted() || address == null || adapter()?.bondedDevices?.none { it.address == address } != false) {
                        result.error("DEVICE", "Selecione uma impressora pareada.", null); return
                    }
                    if (address != selectedAddress()) {
                        if (active?.sending == true) {
                            result.error("BUSY", "Envio em andamento.", null); return
                        }
                        active?.let { endConnection(it, "disconnected", "Conexão encerrada.") }
                        state = "disconnected"
                        val name = adapter()?.bondedDevices?.firstOrNull { it.address == address }?.name
                        prefs.edit().putString(key("address"), address)
                            .putString(key("name"), name)
                            .remove(key("alias")).apply()
                    }
                    result.success(null)
                } catch (_: Exception) { result.error("DEVICE", "Impressora indisponível.", null) }
            }
            "status" -> {
                val session = active
                if (state == "connected" && session != null && !transportReady(session)) {
                    endConnection(session, "disconnected", "Conexão perdida.")
                }
                val selected = if (permitted()) runCatching {
                    val address = selectedAddress()
                    adapter()?.bondedDevices?.firstOrNull { it.address == address }
                }.getOrNull() else null
                result.success(mapOf(
                    "state" to state,
                    "name" to (runCatching { selected?.name }.getOrNull() ?: prefs.getString(key("name"), null)),
                    "address" to selectedAddress(),
                    "alias" to prefs.getString(key("alias"), ""),
                    "method" to prefs.getString(key("method"), "conventional"),
                    "format" to prefs.getString(key("format"), "mm50x30")
                ))
            }
            "connect" -> connect(result)
            "disconnect" -> {
                if (active?.sending == true) {
                    result.error("BUSY", "Envio em andamento.", null); return
                }
                active?.let { endConnection(it, "disconnected", "Conexão encerrada.") }
                state = "disconnected"
                result.success(null)
            }
            "send" -> send(call, result)
            else -> result.notImplemented()
        }
    }

    override fun permissionsResult(requestCode: Int) {
        if (requestCode != this.requestCode) return
        val result = permissionResult ?: return
        permissionResult = null
        if (permitted()) devices(result)
        else result.error("PERMISSION", "Permissão Bluetooth negada.", null)
    }

    private fun transportReady(session: Session): Boolean =
        !session.cancelled.get() && permitted() && runCatching {
            adapter()?.isEnabled == true && session.printer?.isConnected == true
        }.getOrDefault(false)

    private fun connect(result: MethodChannel.Result) {
        if (active != null) {
            result.error("BUSY", "Já existe uma conexão ou tentativa ativa.", null); return
        }
        try {
            val bt = adapter()
            val address = selectedAddress()
            if (!permitted() || bt == null || !bt.isEnabled || address == null ||
                bt.bondedDevices.none { it.address == address }) {
                result.error("DEVICE", "Selecione uma impressora pareada com o Bluetooth ativo.", null); return
            }

            val session = Session(result)
            active = session
            state = "connecting"
            android.util.Log.i("GoldenSkyHmlChannel", "Connect started api=${Build.VERSION.SDK_INT}")
            val handler = Handler(Looper.getMainLooper()) { message ->
                if (active === session) {
                    val payloadType = message.obj?.javaClass?.name ?: "none"
                    android.util.Log.i("GoldenSkyHmlChannel",
                        "Connect event=${message.what} payloadType=$payloadType")
                    when (message.what) {
                        PrinterConstants.Connect.SUCCESS -> if (session.connecting) {
                            if (transportReady(session)) {
                                session.timeout?.let { main.removeCallbacks(it) }
                                session.connecting = false
                                state = "connected"
                                result.success(null)
                            } else endConnection(session, "failed", "O SDK não confirmou o transporte Bluetooth.")
                        }
                        PrinterConstants.Connect.FAILED, PrinterConstants.Connect.CLOSED,
                        PrinterConstants.Connect.NODEVICE -> endConnection(
                            session,
                            if (session.connecting) "failed" else "disconnected",
                            "Conexão Bluetooth encerrada ou indisponível."
                        )
                    }
                }
                true
            }
            val timeout = Runnable {
                if (active === session && session.connecting) {
                    android.util.Log.w("GoldenSkyHmlChannel", "Connect timeout")
                    endConnection(session, "failed", "Tempo de conexão esgotado.")
                }
            }
            session.timeout = timeout
            main.postDelayed(timeout, 20000)
            session.printer = BluetoothPort().btConnnect(activity.applicationContext, address, bt, handler)
        } catch (e: Exception) {
            android.util.Log.w("GoldenSkyHmlChannel",
                "Connect exception=${e.javaClass.name} cause=${e.cause?.javaClass?.name}")
            val session = active
            if (session != null) endConnection(session, "failed", "Falha na conexão.")
            else {
                state = "failed"
                result.error("CONNECT", "Falha na conexão.", null)
            }
        }
    }

    private fun send(call: MethodCall, result: MethodChannel.Result) {
        val session = active
        if (session?.sending == true) {
            result.error("BUSY", "Envio em andamento.", null); return
        }
        if (session == null || state != "connected" || !transportReady(session)) {
            if (session != null && state == "connected") {
                endConnection(session, "disconnected", "Conexão perdida.")
            }
            result.error("NOT_CONNECTED", "Conecte a impressora antes de enviar.", null); return
        }
        val pdf = call.argument<ByteArray>("pdf")
        val count = call.argument<Int>("count") ?: 0
        if (pdf == null || pdf.size > 20 * 1024 * 1024 || count !in 1..100) {
            result.error("INPUT", "Documento inválido.", null); return
        }
        session.sending = true
        worker.execute { renderAndSend(session, pdf, count, result) }
    }
    private fun renderAndSend(session: Session, bytes: ByteArray, count: Int, result: MethodChannel.Result) {
        var file: File? = null
        var started = false
        var setupFailed = false
        var failure: String? = null
        try {
            val printer = session.printer ?: throw IllegalStateException()
            file = File.createTempFile("gs-label-", ".pdf", activity.cacheDir)
            file.writeBytes(bytes)
            val fd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            PdfRenderer(fd).use { pdf ->
                require(pdf.pageCount == count)
                for (i in 0 until pdf.pageCount) pdf.openPage(i).use { page ->
                    require(abs(page.width - 50.0 * 72 / 25.4) <= 2 &&
                        abs(page.height - 30.0 * 72 / 25.4) <= 2)
                }
                for (i in 0 until pdf.pageCount) {
                    if (!transportReady(session)) throw IllegalStateException()
                    pdf.openPage(i).use { page ->
                        val width = GoldenSkyEscPos.widthDots
                        val scale = GoldenSkyEscPos.scale(page.width)
                        val height = GoldenSkyEscPos.height(page.width, page.height)
                        val image = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        try {
                            image.eraseColor(Color.WHITE)
                            page.render(image, null, Matrix().apply { setScale(scale, scale) }, PdfRenderer.Page.RENDER_MODE_FOR_PRINT)
                            val pixels = IntArray(width * height)
                            image.getPixels(pixels, 0, width, 0, 0, width, height)
                            for (n in pixels.indices) {
                                val c = pixels[n]
                                val lum = (Color.red(c) * 299 + Color.green(c) * 587 + Color.blue(c) * 114) / 1000
                                pixels[n] = if (lum < 160) Color.BLACK else Color.WHITE
                            }
                            image.setPixels(pixels, 0, width, 0, 0, width, height)
                            if (!transportReady(session)) throw IllegalStateException()
                            if (!started) {
                                if (printer.sendByteData(GoldenSkyEscPos.startLabelJob()) < 0) {
                                    setupFailed = true
                                    throw IllegalStateException()
                                }
                            }
                            if (!transportReady(session)) throw IllegalStateException()
                            started = true
                            if (printer.printImage(image, width, GoldenSkyEscPos.normalRasterMode) < 0) {
                                throw IllegalStateException()
                            }
                            // Finalization is sent once, after the last raster only.
                            if (printer.sendByteData(GoldenSkyEscPos.pageEnding(i == pdf.pageCount - 1)) < 0) throw IllegalStateException()
                        } finally { image.recycle() }
                    }
                }
            }
        } catch (_: Exception) {
            failure = when {
                started -> "SEND_UNCERTAIN"
                setupFailed -> "TRANSPORT_SETUP"
                else -> "DOCUMENT"
            }
        } finally {
            file?.delete()
            main.post {
                session.sending = false
                val connected = transportReady(session)
                if (active === session && (!connected || started && failure != null || setupFailed)) {
                    endConnection(session, "disconnected", "Conexão encerrada.")
                } else if (active !== session) closePrinter(session)
                if (failure == null) result.success(mapOf("status" to "sent", "count" to count))
                else result.error(failure, if (started)
                    "Envio interrompido. Confira a impressora antes de tentar novamente."
                    else "Documento ou conexão indisponível. Nenhuma etiqueta enviada.", null)
            }
        }
    }

    private fun closePrinter(session: Session) {
        try { session.printer?.closeConnection() } catch (e: Exception) {
            android.util.Log.w("GoldenSkyHmlChannel", "Close exception=${e.javaClass.name}")
        }
    }

    private fun endConnection(session: Session, nextState: String, message: String) {
        if (active !== session) return
        session.timeout?.let { main.removeCallbacks(it) }
        session.cancelled.set(true)
        state = nextState
        if (!session.sending) {
            active = null
            closePrinter(session)
        }
        if (session.connecting) {
            session.connecting = false
            session.connectResult.error("CONNECT", message, null)
        }
    }
    override fun close() {
        closed = true
        channel.setMethodCallHandler(null)
        permissionResult?.error("CLOSED", "Tela encerrada.", null)
        permissionResult = null
        active?.let { endConnection(it, "disconnected", "Conexão encerrada.") }
        worker.shutdown()
    }
}