import 'package:turn_frame_app/turn_frame_app.dart';

import '../online/online_store.dart';

/// Everything of this device that would be missed.
Backup backupOf(OnlineStore online) => Backup(
  game: 'weltraumschlacht',
  parts: [
    online.saves.backupPart,
    ...online.saves.career.backupParts,
    ...online.backupParts,
  ],
);
