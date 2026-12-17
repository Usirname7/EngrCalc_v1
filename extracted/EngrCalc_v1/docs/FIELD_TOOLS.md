# Field tools

Open Tools from the calculator footer or menu. Search for a task, a trade, or a pair of unit symbols such as `mm to in`. Convert keeps quantities separate. Changing a unit changes the interpretation of the number in that box. Feet and inch marks override the unit selector for lengths. Type `5' 3 1/2"` or a bare decimal or fraction. Use a decimal point. Tape results are rounded approximations.

Project saves are independent snapshots in the local SQLite database. Reopen one from Tools → Projects and change its inputs. Saving again adds another entry. Deleting the last entry removes the project from the list. Clearing app data can erase projects.

## Field checks

- Four 24 in pieces from 8 ft stock with 1/8 in kerf require two boards. Cutting assumes equal lengths and square ends with full kerf clearance, except when a factory end fits exactly. It does not optimize mixed cut lengths.
- A 9 × 9 ft slab 4 in thick is 1 yd³ before extra material.
- Material weight search uses the bundled linear and area rates. Three entries without rates are omitted. Verify the material and dimensions against supplier data. Weight does not determine structural capacity.
- The electrical, stairs, plumbing and weld tools calculate quantities only. They do not size breakers, certify code compliance or determine safe loads.

## Engineering notes

Add unit scales in lib/core/field_math.dart by physical dimension. Temperature uses offsets. Reference [NIST SP 811, Appendix B.9](https://www.nist.gov/pml/special-publication-811/nist-guide-si-appendix-b-conversion-factors/nist-guide-si-appendix-b9). Each tool defines an ordered input schema and a result map. Preserve titles and field order when changing tools or migrate existing project snapshots. Each snapshot retains a material rate when applicable.

Run flutter pub get, flutter analyze --no-fatal-infos and flutter test. Linux host tests require the SQLite shared library (libsqlite3-dev on Ubuntu).
