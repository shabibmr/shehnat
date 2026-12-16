import '../../../domain/listings.dart';
sealed class ListingEditorState{const ListingEditorState();}
final class ListingEditorLoading extends ListingEditorState{const ListingEditorLoading();}
final class ListingEditorReady extends ListingEditorState{const ListingEditorReady(this.snapshot);final ListingEditorSnapshot snapshot;}
final class ListingEditorFailure extends ListingEditorState{const ListingEditorFailure();}
