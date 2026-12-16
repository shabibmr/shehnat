import 'dart:typed_data';
import '../../domain/kyc_data.dart';

sealed class KycEvent { const KycEvent(); }
final class KycLoad extends KycEvent { const KycLoad(); }
final class KycCreate extends KycEvent { const KycCreate(); }
final class KycUpload extends KycEvent {
  const KycUpload(this.type,this.filename,this.bytes);
  final String type,filename;
  final Uint8List bytes;
}
final class KycConsentChanged extends KycEvent {
  const KycConsentChanged(this.id,this.accepted);
  final String id;
  final bool accepted;
}
final class KycReviewRequested extends KycEvent {
  const KycReviewRequested(this.draft);
  final KycDraft draft;
}
final class KycReviewCancelled extends KycEvent {
  const KycReviewCancelled();
}
final class KycSubmit extends KycEvent {
  const KycSubmit();
}

final class KycRecover extends KycEvent {
  const KycRecover(this.versionId);
  final String versionId;
}
