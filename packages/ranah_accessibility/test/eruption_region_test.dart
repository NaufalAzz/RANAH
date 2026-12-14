import 'package:flutter_test/flutter_test.dart';
import 'package:ranah_accessibility/ranah_accessibility.dart';

void main() {
  test('bulletin keeps its public citation and omits curation notes', () {
    const reference =
        'Rujukan: Buletin Info Bencana BNPB, Mei.pdf, halaman fisik 8.';
    const publication = 'Tanggal publikasi sumber tidak tercantum.';
    const body =
        'Ringkasan kejadian.\n\nCatatan bukti: catatan internal.\n\n'
        '$reference ID kurasi internal: contoh-1. $publication';

    expect(
      readableNewsBody('Berita arsip', body),
      'Ringkasan kejadian.\n\n$reference $publication',
    );
  });

  test('Padang prioritizes West Sumatra and excludes other islands', () {
    final news = [
      'Gunung Semeru',
      'Gunung Sinabung',
      'Gunung Marapi',
      'Gunung Kerinci',
    ];
    expect(localEruptionNews(news, (e) => e, 'Sumatera Barat'), [
      'Gunung Marapi',
      'Gunung Sinabung',
      'Gunung Kerinci',
    ]);
    expect(localEruptionNews(news, (e) => e, null), news);
    expect(eruptionVolcano('Laporan erupsi Gunung Merapi'), 'Merapi');
    expect(eruptionVolcano('Laporan erupsi Gunung Marapi'), 'Marapi');
    expect(
      eruptionVolcano('Laporan erupsi Gunung Sorik Marapi'),
      'Sorik Marapi',
    );
  });
}
