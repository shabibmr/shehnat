import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/onboarding/domain/evidence_upload.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/bloc/onboarding_state.dart';
import 'support/onboarding_server.dart';

final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4 synthetic'));

Future<EvidenceFailure> failureOf(Future<Object?> f) async {
  try { await f; } on EvidenceUploadException catch (e) { return e.failure; }
  fail('Expected an EvidenceUploadException');
}

void main() {
  group('file rules', () {
    test('accepted types and limits match the documents endpoint', () {
      expect(validateEvidenceFile('trading_profile', 'licence.PDF', 10), 'application/pdf');
      expect(validateEvidenceFile('trading_profile', 'scan.jpeg', 10), 'image/jpeg');
      expect(validateEvidenceFile('trading_profile', 'scan.png', maxEvidenceBytes), 'image/png');
    });
    test('invalid files are classified before upload', () {
      EvidenceFailure f(String name, int size) {
        try { validateEvidenceFile('trading_profile', name, size); } on EvidenceUploadException catch (e) { return e.failure; }
        fail('expected failure');
      }
      expect(f('a.docx', 10), EvidenceFailure.unsupportedType);
      expect(f('a.pdf', maxEvidenceBytes + 1), EvidenceFailure.tooLarge);
      expect(f('a.pdf', 0), EvidenceFailure.empty);
      expect(f('../a.pdf', 10), EvidenceFailure.invalidName);
      expect(f('${'a' * 197}.pdf', 10), EvidenceFailure.invalidName);
      expect(() => validateEvidenceFile('listing_evidence', 'a.pdf', 10), throwsArgumentError);
    });
    test('only transient failures are retryable', () {
      expect(EvidenceFailure.scannerUnavailable.retryable, isTrue);
      expect(EvidenceFailure.rateLimited.retryable, isTrue);
      expect(EvidenceFailure.uncertain.retryable, isTrue);
      expect(EvidenceFailure.unsafeDocument.retryable, isFalse);
      expect(EvidenceFailure.invalidFile.retryable, isFalse);
    });
  });

  group('private authorized upload', () {
    test('sends the exact owner-scoped upload and returns the clean version', () async {
      final server = OnboardingServer();
      final evidence = await server.repository().upload('trading_profile', 'licence.pdf', pdf);
      expect(evidence.versionId, versionId);
      expect(evidence.filename, 'licence.pdf');
      final request = server.requests.single;
      expect(request.headers['authorization'], 'Bearer synthetic');
      expect(jsonDecode(request.body), {'documentType': 'trading_profile', 'filename': 'licence.pdf',
        'mimeType': 'application/pdf', 'base64': base64Encode(pdf)});
    });
    test('scanner outcomes are classified without trusting unscanned files', () async {
      final server = OnboardingServer();
      final repo = server.repository();
      server.uploadResponse = {'documentId': docId, 'documentVersionId': versionId, 'scanStatus': 'pending'};
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.notVerified);
      server.uploadStatus = 422; server.uploadCode = 'unsafe_document';
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.unsafeDocument);
      server.uploadStatus = 503; server.uploadCode = 'scanner_unavailable';
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.scannerUnavailable);
      server.uploadStatus = 503; server.uploadCode = 'document_storage_unavailable';
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.storageUnavailable);
      server.uploadStatus = 400; server.uploadCode = 'file_signature_mismatch';
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.invalidFile);
      server.uploadStatus = 429;
      expect(await failureOf(repo.upload('trading_profile', 'a.pdf', pdf)), EvidenceFailure.rateLimited);
    });
    test('oversized file never dispatches', () async {
      final server = OnboardingServer();
      final big = Uint8List(maxEvidenceBytes + 1);
      expect(await failureOf(server.repository().upload('trading_profile', 'a.pdf', big)), EvidenceFailure.tooLarge);
      expect(server.requests, isEmpty);
    });
  });

  group('upload progress and versioned replacement in the BLoC', () {
    Future<OnboardingState> settle(OnboardingBloc bloc) async {
      await pumpEventQueue();
      return bloc.state;
    }
    test('progress, clean version, failed replacement keeps prior clean version', () async {
      final server = OnboardingServer();
      final bloc = OnboardingBloc(server.repository(), isCurrent: () => true);
      addTearDown(bloc.close);
      bloc.add(const OnboardingLoad());
      await settle(bloc);
      final phases = <EvidencePhase?>[];
      final sub = bloc.stream.listen((s) => phases.add(s.uploads['trading_profile']?.phase));
      addTearDown(sub.cancel);
      bloc.add(OnboardingUpload('trading_profile', 'first.pdf', pdf));
      var s = await settle(bloc);
      expect(phases, [EvidencePhase.uploading, EvidencePhase.clean]);
      expect(s.evidence['trading_profile']?.versionId, versionId);
      server.uploadStatus = 422; server.uploadCode = 'unsafe_document';
      bloc.add(OnboardingUpload('trading_profile', 'second.pdf', pdf));
      s = await settle(bloc);
      expect(s.uploads['trading_profile']?.failure, EvidenceFailure.unsafeDocument);
      expect(s.evidence['trading_profile']?.filename, 'first.pdf');
      expect(s.requiresRefresh, isFalse);
      server.uploadStatus = 503; server.uploadCode = 'scanner_unavailable';
      bloc.add(OnboardingUpload('trading_profile', 'third.pdf', pdf));
      s = await settle(bloc);
      expect(s.uploads['trading_profile']?.failure?.retryable, isTrue);
      server.uploadStatus = 201;
      bloc.add(OnboardingUpload('trading_profile', 'third.pdf', pdf));
      s = await settle(bloc);
      expect(s.uploads['trading_profile']?.phase, EvidencePhase.clean);
      expect(s.evidence['trading_profile']?.filename, 'third.pdf');
    });
  });
}
