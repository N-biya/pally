import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/core/utils/phone.dart';

/// A contact the seller picked: name and the chosen number as E.164 (null
/// if it isn't a valid number).
typedef PickedContact = ({String name, String? phone});

/// System single-contact picker (PRD CUS-5, SEC §7). Uses the OS picker
/// intent, so the app never needs READ_CONTACTS or sees other contacts.
/// Resolves to null when the user backs out.
typedef ContactPicker = Future<PickedContact?> Function();

Future<PickedContact?> pickSystemContact() async {
  final c = await FlutterNativeContactPicker().selectPhoneNumber();
  if (c == null) return null;
  final raw = c.selectedPhoneNumber ?? c.phoneNumbers?.firstOrNull;
  return (
    name: (c.fullName ?? '').trim(),
    phone: raw == null ? null : Phone.normalize(raw),
  );
}

final contactPickerProvider = Provider<ContactPicker>(
  (ref) => pickSystemContact,
);
