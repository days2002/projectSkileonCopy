import 'package:flutter/material.dart';

class AttachmentHelper {
  static IconData getFileIcon(String? url) {
    if (url == null || url.isEmpty) return Icons.attach_file;

    final extension = _getFileExtension(url);
    return _getIconForExtension(extension);
  }

  static String _getFileExtension(String url) {
    try {
      return url.split('.').last.toLowerCase();
    } catch (e) {
      return 'file';
    }
  }

  static IconData _getIconForExtension(String extension) {
    switch (extension) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'cs':
      case 'java':
      case 'cpp':
      case 'c':
      case 'h':
      case 'py':
      case 'js':
      case 'ts':
      case 'dart':
      case 'tsx':
      case 'jsx':
        return Icons.code;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'bmp':
        return Icons.image;
      case 'mp4':
      case 'avi':
      case 'mov':
      case 'mkv':
        return Icons.video_library;
      case 'mp3':
      case 'wav':
      case 'flac':
        return Icons.music_note;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.folder_zip;
      default:
        return Icons.attach_file;
    }
  }

  static String getFileSizeString(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String getFileNameFromUrl(String url) {
    try {
      return url.split('/').last;
    } catch (e) {
      return 'attachment';
    }
  }

  static bool isPreviewable(String? url) {
    if (url == null || url.isEmpty) return false;

    final extension = _getFileExtension(url);
    final previewableExtensions = [
      'pdf',
      'jpg',
      'jpeg',
      'png',
      'gif',
      'txt',
      'md',
    ];

    return previewableExtensions.contains(extension);
  }
}
