import 'package:flutter/material.dart';
import 'package:path_parsing/path_parsing.dart';

// Exact SVG geometry and design tokens from the owner's approved HTML.
// path_parsing 1.1.0 already belongs to the unchanged pdf dependency lock.
const cashPurple=Color(0xff7350b1),cashPurpleDark=Color(0xff5e3c97),cashPale=Color(0xfff2edf8),cashBackground=Color(0xfff6f3f9),cashInk=Color(0xff272330),cashMuted=Color(0xff696473),cashLine=Color(0xffe8e2ee),cashGreen=Color(0xff147b49),cashGreenBg=Color(0xffedf7f0),cashRed=Color(0xffbb343e),cashRedBg=Color(0xfffceff0);
const cashIconSvg=<String,String>{
"wallet": r'''<path d="M20 8V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h15a1 1 0 0 0 1-1v-8a2 2 0 0 0-2-2H5a2 2 0 0 1 0-4"/><path d="M21 12h-5a2 2 0 0 0 0 4h5"/><path d="M16 14h.01"/>''',
"cash": r'''<rect x="2" y="5" width="20" height="14" rx="2"/><circle cx="12" cy="12" r="3"/><path d="M6 12h.01M18 12h.01"/>''',
"pix": r'''<path d="M3 11 10 4a3 3 0 0 1 4 0l7 7a1.5 1.5 0 0 1 0 2l-7 7a3 3 0 0 1-4 0l-7-7a1.5 1.5 0 0 1 0-2Z"/><path d="M5 8h2.5L11 11a1.5 1.5 0 0 0 2 0l3.5-3H19M5 16h2.5l3.5-3a1.5 1.5 0 0 1 2 0l3.5 3H19"/>''',
"card": r'''<rect x="2" y="4" width="20" height="16" rx="3"/><path d="M2 9h20M6 15h4M14 15h2"/>''',
"users": r'''<circle cx="9" cy="8" r="3"/><path d="M2 20v-2a5 5 0 0 1 5-5h4a5 5 0 0 1 5 5v2M16 5a3 3 0 0 1 0 6M18 14a5 5 0 0 1 4 4v2"/>''',
"other": r'''<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>''',
"calendar": r'''<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M16 3v4M8 3v4M3 10h18"/>''',
"check": r'''<path d="m5 12 4 4L19 6"/>''',
"in": r'''<path d="M18 6 6 18M6 8v10h10"/>''',
"out": r'''<path d="M6 18 18 6M8 6h10v10"/>''',
"history": r'''<path d="M3 12a9 9 0 1 1 2.7 6.4M3 5v7h7M12 7v5l3 2"/>''',
"edit": r'''<path d="M12 20H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h13M13 15l-1 4 4-1 6-6-3-3Z"/>''',
"report": r'''<path d="M7 3h7l5 5v13H5V3h2ZM14 3v6h5M8 13h8M8 17h6"/>''',
"print": r'''<path d="M7 8V3h10v5M7 17H4a1 1 0 0 1-1-1v-5a3 3 0 0 1 3-3h12a3 3 0 0 1 3 3v5a1 1 0 0 1-1 1h-3"/><path d="M7 14h10v7H7zM17 11h.01"/>''',
"monitor": r'''<rect x="2" y="3" width="20" height="14" rx="2"/><path d="M12 17v4M8 21h8"/>''',
"phone": r'''<rect x="6" y="2" width="12" height="20" rx="3"/><path d="M11 18h2"/>''',
"info": r'''<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 7h.01"/>''',
"refresh": r'''<path d="M20 11a8 8 0 0 0-14-5L3 9M3 3v6h6M4 13a8 8 0 0 0 14 5l3-3M21 21v-6h-6"/>''',
};
class CashVisualIcon extends StatelessWidget {
 final String name;final double size;final Color color;
 const CashVisualIcon(this.name,{super.key,this.size=21,this.color=cashPurple});
 @override Widget build(BuildContext context)=>SizedBox(width:size,height:size,child:CustomPaint(painter:_IconPainter(name,color)));
}
class _CanvasPath extends PathProxy {
 final Path path=Path();
 @override void moveTo(double x,double y)=>path.moveTo(x,y);
 @override void lineTo(double x,double y)=>path.lineTo(x,y);
 @override void cubicTo(double x1,double y1,double x2,double y2,double x3,double y3)=>path.cubicTo(x1,y1,x2,y2,x3,y3);
 @override void close()=>path.close();
}
class _IconPainter extends CustomPainter {
 final String name;final Color color;_IconPainter(this.name,this.color);
 @override void paint(Canvas canvas,Size size){
  canvas.save();canvas.scale(size.width/24,size.height/24);
  final paint=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=1.7..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round;
  final source=cashIconSvg[name]!;
  for(final match in RegExp(r'<path d="([^"]+)"').allMatches(source)){final proxy=_CanvasPath();writeSvgPathDataToPath(match.group(1),proxy);canvas.drawPath(proxy.path,paint);}
  for(final match in RegExp(r'<(rect|circle) ([^>]+)').allMatches(source)){
   final attrs={for(final m in RegExp(r'(\w+)="([0-9.]+)"').allMatches(match.group(2)!))m.group(1)!:double.parse(m.group(2)!)};
   if(match.group(1)=='rect'){final rect=Rect.fromLTWH(attrs['x']!,attrs['y']!,attrs['width']!,attrs['height']!);canvas.drawRRect(RRect.fromRectAndRadius(rect,Radius.circular(attrs['rx']??0)),paint);}
   else{canvas.drawCircle(Offset(attrs['cx']!,attrs['cy']!),attrs['r']!,paint);}
  }canvas.restore();
 }
 @override bool shouldRepaint(_IconPainter old)=>name!=old.name||color!=old.color;
}
Widget cashVisualHeading(String title,String icon,{String? subtitle})=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[CashVisualIcon(icon),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700,letterSpacing:-.35,color:cashInk)),if(subtitle!=null)...[const SizedBox(height:4),Text(subtitle,style:const TextStyle(fontSize:13,color:cashMuted))]]))]);
Widget cashVisualLine(String label,String value,{Color color=cashInk,bool bold=false})=>Builder(builder:(context)=>Padding(padding:const EdgeInsets.symmetric(vertical:7),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Text(label,style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?12:14,fontWeight:bold?FontWeight.w700:FontWeight.w400,color:cashInk))),const SizedBox(width:12),Text(value,textAlign:TextAlign.right,style:TextStyle(fontSize:MediaQuery.sizeOf(context).width<=650?12:14,fontWeight:FontWeight.w600,color:color,fontFeatures:const [FontFeature.tabularFigures()]))])));

class CashVisualScope extends StatelessWidget {
 final Widget child;const CashVisualScope({super.key,required this.child});
 @override Widget build(BuildContext context){final base=Theme.of(context);return Theme(data:base.copyWith(
  colorScheme:base.colorScheme.copyWith(primary:cashPurple,onPrimary:Colors.white,onSurface:cashInk,surface:Colors.white,outline:cashLine),
  filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(backgroundColor:cashPurple,foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(horizontal:15,vertical:12),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(9)),textStyle:base.textTheme.labelLarge?.copyWith(fontSize:14,fontWeight:FontWeight.w600))),
  outlinedButtonTheme:OutlinedButtonThemeData(style:OutlinedButton.styleFrom(foregroundColor:cashPurpleDark,side:const BorderSide(color:cashLine),padding:const EdgeInsets.symmetric(horizontal:15,vertical:12),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(9)),textStyle:base.textTheme.labelLarge?.copyWith(fontSize:14,fontWeight:FontWeight.w600))),
 ),child:child);}
}
