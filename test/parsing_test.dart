import 'package:flutter_test/flutter_test.dart';
import 'package:x_recover_android/services/fs_utils.dart';
import 'package:x_recover_android/services/media_backup.dart';

void main() {
  test('parses MediaStore content rows with commas in values', () {
    const keys = ['_id', '_size', 'bucket_display_name', '_data'];
    final r = parseContentRow(
        'Row: 0 _id=12, _size=2048, bucket_display_name=Tatil, 2024, _data=/storage/emulated/0/DCIM/Tatil, 2024/a.jpg',
        keys);
    expect(r['_id'], '12');
    expect(r['_size'], '2048');
    expect(r['bucket_display_name'], 'Tatil, 2024');
    expect(r['_data'], '/storage/emulated/0/DCIM/Tatil, 2024/a.jpg');
  });

  test('safeName strips Windows-invalid characters', () {
    expect(safeName('a/b:c*?'), 'a_b_c__');
    expect(safeName('CON'), '_CON');
    expect(safeName('Albüm. '), 'Albüm');
  });

  test('formatBytes uses Turkish decimal comma', () {
    expect(formatBytes(1536), '1,5 KB');
    expect(formatBytes(0), '0 B');
  });
}
