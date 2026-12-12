import 'dart:convert';
import 'dart:typed_data';
import '../domain/expenses.dart';

/// Migration 147 request preparation only. The backend scanner remains
/// authoritative. No transport, automatic retry, or local proof of ownership.
ExpenseJson expenseEvidencePayload(String filename,Uint8List bytes){
  if(filename.trim().isEmpty||filename.length>200||RegExp(r'[\\/\x00-\x1f]').hasMatch(filename)||bytes.isEmpty||bytes.length>5242880){
    throw const FormatException('Invalid evidence metadata');
  }
  final lower=filename.toLowerCase();
  final (String mime,List<int> signature)=switch(lower){
    final x when x.endsWith('.pdf')=>('application/pdf',[37,80,68,70,45]),
    final x when x.endsWith('.jpg')||x.endsWith('.jpeg')=>('image/jpeg',[255,216,255]),
    final x when x.endsWith('.png')=>('image/png',[137,80,78,71,13,10,26,10]),
    _=>throw const FormatException('Unsupported evidence type'),
  };
  if(bytes.length<signature.length||!List.generate(signature.length,(i)=>bytes[i]==signature[i]).every((v)=>v)){
    throw const FormatException('Evidence signature mismatch');
  }
  return {'documentType':'expense_evidence','filename':filename,'mimeType':mime,'base64':base64Encode(bytes)};
}

/// Exact server receipt, not a recovery mechanism or permission to submit.
final class ExpenseEvidenceReceipt{
  ExpenseEvidenceReceipt.fromJson(ExpenseJson j):documentId=expenseId(j['documentId']),
    evidence=ExpenseEvidence(versionId:expenseId(j['documentVersionId']),documentType:'expense_evidence',scanStatus:j['scanStatus'] as String);
  final String documentId;
  final ExpenseEvidence evidence;
}
