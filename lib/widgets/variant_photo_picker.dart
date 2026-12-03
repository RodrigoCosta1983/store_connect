import 'package:flutter/material.dart';
import '../services/web_product_photo.dart';

class VariantPhotoPicker extends StatefulWidget {
  final LocalProductPhoto? photo;
  final ValueChanged<LocalProductPhoto?> onChanged;
  final String selectLabel, clearLabel;
  final bool primary;
  final String? existingUrl;
  const VariantPhotoPicker({super.key, this.photo, required this.onChanged,
    this.selectLabel = 'Escolher foto própria', this.clearLabel = 'Herdar foto do pai',this.primary=false,this.existingUrl});

  @override
  State<VariantPhotoPicker> createState() => _VariantPhotoPickerState();
}

class _VariantPhotoPickerState extends State<VariantPhotoPicker> {
  bool picking = false;
  String? error;

  Future<void> select() async {
    setState(() { picking = true; error = null; });
    try {
      final file = await pickProductImage();
      if (file == null) return;
      final photo = LocalProductPhoto(await file.readAsBytes());
      if (mounted) widget.onChanged(photo);
    } catch (_) {
      if (mounted) setState(() => error = 'Não foi possível ler a foto. Escolha JPG, PNG, GIF ou WebP.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ImageProvider? preview=widget.photo!=null?MemoryImage(widget.photo!.bytes):
      widget.existingUrl!=null&&widget.existingUrl!.isNotEmpty?NetworkImage(widget.existingUrl!):null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if(widget.primary)Center(child:GestureDetector(onTap:picking?null:select,child:CircleAvatar(radius:40,
      backgroundColor:Colors.grey.shade200,
      backgroundImage:preview,onBackgroundImageError:preview==null?null:(_,__) {if(mounted)setState(()=>error='Não foi possível carregar a prévia da foto.');},
      child:widget.photo==null&&(widget.existingUrl==null||widget.existingUrl!.isEmpty)?const Icon(Icons.add_a_photo,size:40,color:Colors.grey):null)))
    else if (widget.photo != null) Image.memory(widget.photo!.bytes, width: 64, height: 64, fit: BoxFit.cover),
    Wrap(children: [
      OutlinedButton.icon(onPressed: picking ? null : select, icon: const Icon(Icons.photo), label: Text(widget.selectLabel)),
      TextButton(onPressed: picking ? null : () => widget.onChanged(null), child: Text(widget.clearLabel)),
    ]),
    if (error != null) Text(error!),
  ]);
  }
}

