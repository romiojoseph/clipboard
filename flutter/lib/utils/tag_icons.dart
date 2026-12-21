import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

class TagIcons {
  TagIcons._();

  static IconData getIcon(String tag) {
    switch (tag) {
      case 'Work':
        return PhosphorIconsRegular.briefcase;
      case 'Personal':
        return PhosphorIconsRegular.user;
      case 'Important':
        return PhosphorIconsRegular.star;
      case 'Todo':
        return PhosphorIconsRegular.checkCircle;
      case 'Code':
        return PhosphorIconsRegular.code;
      case 'Design':
        return PhosphorIconsRegular.palette;
      case 'Finance':
        return PhosphorIconsRegular.coin;
      case 'Shopping':
        return PhosphorIconsRegular.shoppingBag;
      case 'Travel':
        return PhosphorIconsRegular.airplane;
      case 'Health':
        return PhosphorIconsRegular.heart;
      case 'Education':
        return PhosphorIconsRegular.graduationCap;
      case 'Research':
        return PhosphorIconsRegular.magnifyingGlass;
      case 'Reference':
        return PhosphorIconsRegular.book;
      case 'Communication':
        return PhosphorIconsRegular.chat;
      case 'Social':
        return PhosphorIconsRegular.users;
      case 'Creative':
        return PhosphorIconsRegular.paintBrush;
      case 'Media':
        return PhosphorIconsRegular.image;
      case 'Legal':
        return PhosphorIconsRegular.gavel;
      case 'Passwords':
        return PhosphorIconsRegular.key;
      case 'Addresses':
        return PhosphorIconsRegular.addressBook;
      case 'Links':
        return PhosphorIconsRegular.link;
      case 'Ideas':
        return PhosphorIconsRegular.lightbulb;
      case 'Notes':
        return PhosphorIconsRegular.note;
      case 'Drafts':
        return PhosphorIconsRegular.file;
      case 'Receipts':
        return PhosphorIconsRegular.receipt;
      case 'Paths':
        return PhosphorIconsRegular.folderOpen;
      case 'Commands':
        return PhosphorIconsRegular.terminalWindow;
      case 'Git':
        return PhosphorIconsRegular.gitCommit;
      case 'Prompts':
        return PhosphorIconsRegular.textAa;
      default:
        return PhosphorIconsRegular.tag;
    }
  }

  static PhosphorDuotoneIconData getDuotoneIcon(String tag) {
    switch (tag) {
      case 'Work':
        return PhosphorIconsDuotone.briefcase;
      case 'Personal':
        return PhosphorIconsDuotone.user;
      case 'Important':
        return PhosphorIconsDuotone.star;
      case 'Todo':
        return PhosphorIconsDuotone.checkCircle;
      case 'Code':
        return PhosphorIconsDuotone.code;
      case 'Design':
        return PhosphorIconsDuotone.palette;
      case 'Finance':
        return PhosphorIconsDuotone.coin;
      case 'Shopping':
        return PhosphorIconsDuotone.shoppingBag;
      case 'Travel':
        return PhosphorIconsDuotone.airplane;
      case 'Health':
        return PhosphorIconsDuotone.heart;
      case 'Education':
        return PhosphorIconsDuotone.graduationCap;
      case 'Research':
        return PhosphorIconsDuotone.magnifyingGlass;
      case 'Reference':
        return PhosphorIconsDuotone.book;
      case 'Communication':
        return PhosphorIconsDuotone.chat;
      case 'Social':
        return PhosphorIconsDuotone.users;
      case 'Creative':
        return PhosphorIconsDuotone.paintBrush;
      case 'Media':
        return PhosphorIconsDuotone.image;
      case 'Legal':
        return PhosphorIconsDuotone.gavel;
      case 'Passwords':
        return PhosphorIconsDuotone.key;
      case 'Addresses':
        return PhosphorIconsDuotone.addressBook;
      case 'Links':
        return PhosphorIconsDuotone.link;
      case 'Ideas':
        return PhosphorIconsDuotone.lightbulb;
      case 'Notes':
        return PhosphorIconsDuotone.note;
      case 'Drafts':
        return PhosphorIconsDuotone.file;
      case 'Receipts':
        return PhosphorIconsDuotone.receipt;
      case 'Paths':
        return PhosphorIconsDuotone.folderOpen;
      case 'Commands':
        return PhosphorIconsDuotone.terminalWindow;
      case 'Git':
        return PhosphorIconsDuotone.gitCommit;
      case 'Prompts':
        return PhosphorIconsDuotone.textAa;
      default:
        return PhosphorIconsDuotone.tag;
    }
  }

  static IconData getFillIcon(String tag) {
    switch (tag) {
      case 'Work':
        return PhosphorIconsFill.briefcase;
      case 'Personal':
        return PhosphorIconsFill.user;
      case 'Important':
        return PhosphorIconsFill.star;
      case 'Todo':
        return PhosphorIconsFill.checkCircle;
      case 'Code':
        return PhosphorIconsFill.code;
      case 'Design':
        return PhosphorIconsFill.palette;
      case 'Finance':
        return PhosphorIconsFill.coin;
      case 'Shopping':
        return PhosphorIconsFill.shoppingBag;
      case 'Travel':
        return PhosphorIconsFill.airplane;
      case 'Health':
        return PhosphorIconsFill.heart;
      case 'Education':
        return PhosphorIconsFill.graduationCap;
      case 'Research':
        return PhosphorIconsFill.magnifyingGlass;
      case 'Reference':
        return PhosphorIconsFill.book;
      case 'Communication':
        return PhosphorIconsFill.chat;
      case 'Social':
        return PhosphorIconsFill.users;
      case 'Creative':
        return PhosphorIconsFill.paintBrush;
      case 'Media':
        return PhosphorIconsFill.image;
      case 'Legal':
        return PhosphorIconsFill.gavel;
      case 'Passwords':
        return PhosphorIconsFill.key;
      case 'Addresses':
        return PhosphorIconsFill.addressBook;
      case 'Links':
        return PhosphorIconsFill.link;
      case 'Ideas':
        return PhosphorIconsFill.lightbulb;
      case 'Notes':
        return PhosphorIconsFill.note;
      case 'Drafts':
        return PhosphorIconsFill.file;
      case 'Receipts':
        return PhosphorIconsFill.receipt;
      case 'Paths':
        return PhosphorIconsFill.folderOpen;
      case 'Commands':
        return PhosphorIconsFill.terminalWindow;
      case 'Git':
        return PhosphorIconsFill.gitCommit;
      case 'Prompts':
        return PhosphorIconsFill.textAa;
      default:
        return PhosphorIconsFill.tag;
    }
  }
}
