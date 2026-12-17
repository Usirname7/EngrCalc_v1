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

## EngrCalc Jobs 1.1 preview

The field-tools workflow gives this preview an application ID ending in .jobs so an earlier preview can stay installed. Each installation has its own project database. Preview signing is temporary. Export records before uninstalling. A PDF is a report, not a database backup.

1. Choose Tools → Projects → New project. The first saved entry creates the project. Add a material, labor, or choose Calculate and save the result.
2. In Calculations, choose Use result in shopping list. Select a result, verify the quantity and sale unit, and enter a price or leave it blank. For example, a tile count must be divided by tiles per carton and rounded up if pricing cartons.
3. Tap items to edit. Checkboxes track purchases without removing their cost. USD totals exclude taxes and fees. Blank prices appear as pending. Labor uses hours × hourly rate. A copied quantity is independent of later recalculations.
4. Use Print / save PDF to select the Android PDF destination, or Share PDF to choose an app. PDF generation uses bundled fonts. No network service is required.

### Scope and assumptions

- Mixed cuts uses best-fit decreasing for one type of stock and up to 2,000 pieces. Check layout and end trim. The stair illustration uses an illustrative width. Tile counts use a centered rectangular grid without reuse. Sheet materials assume usable offcuts. Actual product dimensions and yields govern.
- AISC Shapes Database v16.0 uses the bundled US fields. E is lb/ft, AM is Ix and AO is Sx. Wide-flange profiles can populate the elastic beam worksheet. Superpose a full uniform load and center point load on simple supports. Enter self-weight explicitly. Reactions, moment, stress and displacement do not address load combinations, connections, lateral restraint, instability, shear or allowable capacity.
- AC load totals are connected VA. Voltage drop assumes resistive conductors and unity power factor. Conduit fill uses a single conductor size with user-provided areas and limit. The pipe bore tool uses Q = AV only. Confirm electrical and plumbing requirements separately.
- Consumables use an ideal equal-leg fillet, density, deposition efficiency and user allowances. Results are quantities only.

References: [AISC shapes](https://www.aisc.org/aisc/publications/steel-construction-manual/shapes-database-v160/), [simple beams](https://www.shitaoshi.web.illinois.edu/resources/tools/01-simple-beams.html).
