# Food for me · 1.0.0 candidate

## Try the complete flow

Use fictional data in the browser preview. On mobile, open **Food for me** from Home. Choose **Read clinician instructions**, paste these lines, check each proposed rule and confirm.

```text
Limit added sugar to 20 g/day
Limit saturated fat to 15 g/day
Limit sodium to 1800 mg/day
Max carbs 20 g/snack
Target fibre 30 g/day
```

These values are a software fixture. The app provides no default clinical prescription.

1. Choose **Add blood report**. Enter a past collection date and a sample line such as `LDL 110 mg/dL 0–100`. Check the displayed units and range. Select and confirm. Use the menu under the relevant rule to associate a report if the clinician linked the two. This link explains the rule to the user. Deleting a reading removes the link and leaves the confirmed rule unchanged.
2. Under **Food diary**, log earlier intake using 14 g of added sugar, 12 g of saturated fat and 1,200 mg sodium. Leave Snack off. Unknown fibre does not impose a limit.
3. Use **No barcode? Add a label**. Create a fictional biscuit with 68 g carbohydrate, 24 g total and added sugars, 12 g saturated fat, 20 g total fat, 7 g protein, 480 kcal and 420 mg sodium per 100 g. Add honey to ingredients and choose the no-added-sugar claim to see the conflict.
4. Open **Food for me** from this result. Select Snack and confirm the diary is current. The ceiling is 25 g because both 6 g of added sugar and 3 g saturated fat remain. At 20 g, each uses 80% of its remaining allowance. Changing the sensitivity slider to +25% reduces the ceiling to 20 g. Logging stores the label values and resets confirmation.
5. Delete the sample data. Private data and ordinary scan history are separate.

## Decision rules

The ordinary grade is unchanged. The portion engine evaluates confirmed rules, recorded meals, trace and ingredient checks. It never derives a diet from a lab flag or free-text profile. Supported English instructions require a nutrient, an explicit limit or goal, a compatible unit and a time scope. Targets track progress. Maxima restrict portions. Conflicting caps and duplicate rules require review. Avoidance phrases use literal matching. Always check the actual packaging and consult the prescribing professional about restrictions.

Daily totals use local calendar dates. A snack counts all snack entries today unless you start a new one for the current screen. The sensitivity setting inflates only this product’s concentrations for upper bounds. No empirical error distribution is assumed. For each positive concentration the ceiling is 100 times the remaining amount divided by the adjusted concentration. The smallest bound wins. Display rounds down to whole grams or millilitres. A ceiling can use every remaining unit for the day. It is neither a serving recommendation nor medical clearance.

Missing or unconfirmed required values block a ceiling. A finite bound is absent when every applicable concentration is zero. A portion over 100% of a remaining maximum is flagged. The 80% notice is a display convention. Same-category options compare up to 500 recent scans using equal portions and matching units. The three lowest maximum shares below the current product are shown if they fit. No personal ranking runs with exclusions or allergies. The ordinary public comparison remains independent.

## Files and privacy

Android and iOS support local camera, gallery and unlocked PDF input up to 10 pages and 15 MiB. A PDF is rendered one page at a time. Recognition uses the existing on-device scanner. It can lose columns, decimal points, negations, units and line breaks. Review against the original. Unrecognised rows are excluded. Only selected readings and confirmed instructions are retained. The browser and desktop previews accept typed input and only keep a session copy. The mobile plan uses a separate secure storage key. Keep a personal backup of original clinician documents.

## Release validation still required

- Test camera, picking, PDF rendering, cancellation, corrupt files, OCR errors, secure storage persistence and deletion on actual Android and iOS devices. Verify OS backup and cache behaviour.
- Complete IPFB-100 with audited pack images and measured errors. The four Indian beverage transcriptions in test/acquisition/india_beverages_test.dart use synthetic coordinates. They test parsing, not camera accuracy.
- Have a dietitian and relevant clinicians review the user flow, warnings and failure cases. Review current Indian advertising rules, privacy obligations and release claims before distribution.
- Check dependency licences, signing, platform permissions and store requirements. The candidate has no public release or clinical approval.
