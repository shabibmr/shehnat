import 'dart:typed_data';
import '../../domain/listing_plan.dart';
sealed class PlanningEvent{const PlanningEvent();}
final class PlanningLoad extends PlanningEvent{const PlanningLoad();}
final class PlanningTemplatePage extends PlanningEvent{const PlanningTemplatePage(this.offset);final int offset;}
final class PlanningSave extends PlanningEvent{const PlanningSave(this.plan);final ListingPlan plan;}
final class PlanningUpload extends PlanningEvent{const PlanningUpload(this.filename,this.bytes);final String filename;final Uint8List bytes;}
