import 'dart:typed_data';

import 'package:payload_cms_flutter_sdk/public/upload/file_upload.dart';
import 'package:test/test.dart';

void main()
{
    test('file upload should default the mime type when none is supplied', ()
    {
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png');

        expect(file.mimeType, 'application/octet-stream');
    });

    test('file upload should default the mime type when empty is supplied', ()
    {
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: '');

        expect(file.mimeType, 'application/octet-stream');
    });

    test('file upload should keep the supplied mime type', ()
    {
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: 'image/png');

        expect(file.mimeType, 'image/png');
    });

    test('file upload should default the mime type when null is supplied explicitly', ()
    {
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: null);

        expect(file.mimeType, 'application/octet-stream');
    });
}
