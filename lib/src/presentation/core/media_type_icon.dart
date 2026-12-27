import 'package:fluent_ui/fluent_ui.dart';

import '../../domain/entities/source_file.dart';

extension MediaTypeIcon on MediaType {
  IconData get icon => switch (this) {
        MediaType.video => FluentIcons.video,
        MediaType.pdf => FluentIcons.page,
        MediaType.image => FluentIcons.photo2,
        MediaType.text => FluentIcons.text_document,
      };
}
