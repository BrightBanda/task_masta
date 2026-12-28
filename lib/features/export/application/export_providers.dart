import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../data/data_export_service.dart';

final dataExportServiceProvider = Provider<DataExportService>(
  (ref) => DataExportService(ref.watch(databaseProvider)),
);
