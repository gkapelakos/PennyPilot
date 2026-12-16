import '../../data/models/transaction_model.dart';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/ledger_exchange.dart';
import '../providers/database_provider.dart';
import '../providers/ledger_provider.dart';

class ExchangeCard extends ConsumerStatefulWidget {
  const ExchangeCard({super.key});
  @override
  ConsumerState<ExchangeCard> createState()=>_ExchangeState();
}

// Keep isolate closures away from the widget tree and native database handles.
Future<Uint8List> _seal(String password,List<Map<String,dynamic>> rows) =>
    Isolate.run(()=>LedgerExchange.seal(password,rows));
Future<List<TransactionModel>> _open(String password,Uint8List bytes) =>
    Isolate.run(()=>LedgerExchange.open(password,bytes));

class _ExchangeState extends ConsumerState<ExchangeCard>{
  bool busy=false;
  Future<void> transfer(bool send)async{
    if(busy)return;
    String secret='',confirm='';
    final password=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(
      builder:(ctx,update)=>AlertDialog(scrollable:true,title:Text(send?'Encrypt ledger':'Unlock ledger'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          TextField(obscureText:true,autocorrect:false,enableSuggestions:false,onChanged:(s)=>update(()=>secret=s),decoration:const InputDecoration(labelText:'Passphrase',helperText:'At least 12 characters')),
          if(send)TextField(obscureText:true,autocorrect:false,enableSuggestions:false,onChanged:(s)=>update(()=>confirm=s),decoration:const InputDecoration(labelText:'Repeat passphrase')),
        ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
          FilledButton(onPressed:secret.trim().length>=12 && (!send||confirm==secret)?()=>Navigator.pop(ctx,secret):null,child:const Text('Continue'))])));
    if(password==null||!mounted)return;
    setState(()=>busy=true);
    try {
      if(send){
        final rows=ref.read(ledgerProvider).requireValue.map(LedgerExchange.row).toList();
        final bytes=await _seal(password,rows);
        if(!mounted)return;
        await FilePicker.platform.saveFile(fileName:'PennyPilot.ppl',bytes:bytes);
      }else{
        final result=await FilePicker.platform.pickFiles();
        if(result==null || !mounted)return;
        final file=result.files.single;
        if(file.size>LedgerExchange.maxSize || file.path==null)throw const FormatException();
        final rows=await _open(password,await File(file.path!).readAsBytes());
        if(!mounted)return;
        final count=LedgerExchange.additions(ref.read(ledgerProvider).requireValue,rows).length;
        final approved=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
          title:Text('$count new transactions'),
          content:const Text('Matching purchases are skipped. Changed entries may appear as separate purchases. No existing records will be removed.'),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Close')),
            if(count>0)FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Merge'))]));
        if(approved!=true||!mounted)return;
        final added=await LedgerExchange.merge(ref.read(isarProvider),ref.read(ledgerProvider).requireValue,rows);
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Added $added transactions.')));
      }
    }catch(_){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not transfer the ledger. Check the file, size and passphrase.')));
    }finally{
      if(mounted)setState(()=>busy=false);
    }
  }
  @override
  Widget build(BuildContext context){
    final ready=ref.watch(ledgerProvider).asData!=null && !busy;
    return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Sync between devices',style:Theme.of(context).textTheme.titleMedium),
      const SizedBox(height:8),
      const Text('Save an encrypted ledger and open it on your other device. Repeat in reverse for two-way transfer. Only new transactions are merged. Edits, deletions, splits, subscriptions and settings stay local.'),
      const SizedBox(height:12),
      if(busy)const LinearProgressIndicator(),
      Wrap(spacing:8,children:[
        FilledButton.tonal(onPressed:ready?()=>transfer(true):null,child:const Text('Save file')),
        OutlinedButton(onPressed:ready?()=>transfer(false):null,child:const Text('Merge file')),
      ]),
    ])));
  }
}
