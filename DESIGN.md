# Schoolity interface

Software: a student gradebook and school-records application for Anoka-Hennepin.

## Direction

Use a monochrome web palette in light and dark mode. Sidebar, summary, course icons, and custom dropdowns share neutral surfaces and black-and-white selection states. The signed-in iOS app uses the system's own grouped surfaces, semantic label colors, Liquid Glass chrome and Dynamic Type system faces, keeping only the ink accent from the website. Its sign-in screens follow that same appearance and float their card as Liquid Glass on the shared canvas. Native iOS accent settings remain independent. Inter and Inter Tight remain the web faces. The product's live grades, assignments, schedules, and records carry each screen. Preserve all routes, calculations, authentication, and data fields. No marketing hero, photographs, decorative effects, timed content, or invented figures belong in the signed-in application.

The main action is opening a course. Put the course title and secondary teacher/location details on the left and a readable grade on the right. At accessibility text sizes, stack these elements in reading order. The iOS login and saved-sign-in screens keep the brand mark and the StudentVUE context above one credential card, whose actions sit beneath it: the card is Liquid Glass and the primary action is an ink-filled capsule written in the page's own background, so it stays legible in Light and Dark Mode.

The web sign-in surface holds its light palette on the signed-out shell rather than on the page, so the Privacy and Account dialogs opened from it stay light and never follow the workspace theme. Its rail lists the workspace's surfaces as plain text, with no mock grades, percentages, or other invented figures. A filled ink control takes its text, hover, and pressed values from tokens, so no surface restates a palette.

## Shared system

- Lightly tinted canvas, one surface level, fine separators, consistent 16–20 point/pixel surface corners. Keep dark mode equally restrained, with brighter text and neutral icon marks. The iPhone takes its canvas, panels, fills and separators from the system's grouped colors, so Light, Dark and Increase Contrast come from the platform.
- A 44 point/pixel minimum control target and a visible keyboard focus ring on the web.
- Equal page gutters. Mobile layouts stack before text or controls become compressed.
- Course grades use tabular numerals, clear weight, and restrained color; the graph line keeps its fixed Schoolity color.
- Supporting text remains legible. Web body text is 15–16 pixels, metadata at least 13 pixels; iOS uses semantic fonts and Dynamic Type.
- One type scale carries every size. Body, metadata, headings, page titles, large figures, and brand marks read from tokens, and nothing renders below 13 pixels on the web.
- On iOS a choice is a native menu picker, so the reporting period, the schedule term and the course-history filters open the platform's own list. The segmented control stays only for switching sections on one screen.
- A hypothetical score is accepted only when it reads as a non-negative number. Unreadable input stays in the field with an inline hint and never moves the estimate; web and iPhone behave the same way.
- The gradebook summary is the mean of the course estimates beside the course count. Name it plainly as the course average; never label it unweighted or imply GPA weighting.
- Web navigation mirrors the iPhone's tabs: Gradebook and Schedule first, then Records (Student Info, Attendance, Course History, Documents), then Messages (Inbox). Documents are records, not messages, on both surfaces.
- Long-press is never the only path to class customization: the course screen carries a Customize action in its toolbar, and holding a schedule class lifts the row and offers "Customize class" — the same native menu the gradebook's course rows show — which VoiceOver also reaches as a row action. The schedule row keeps no paintbrush control.
- The gradebook's course rows show Schoolity estimates; the district's grade appears on the course screen beside the estimate. A course's letter grade is the letter the district reports for it, the same letter StudentVUE shows; Schoolity's own A–F letter appears only for a course the district sends no letter for. A hidden assignment the district still sends is listed with a Hidden tag at the top of its course, counted only through the district's own category totals, and never scored here, because its score is not published yet.
- On iOS the course screen names both figures plainly — School grade and Schoolity estimate — without the web's About estimates disclosure. The school grade keeps the district's own precision: a whole number, one decimal, or two, never padded with a figure the district did not report.
- A hypothetical reset can be undone in one tap on the web, and a score above the points possible says so next to the figure without blocking the trial.
- Section failures name the section and keep the retry beside them. They are pinned above the section's content, so a refresh that fails while stale grades are still on screen says so without scrolling. A section that is still loading shows its placeholder rather than an empty card.
- Spacing follows the 4 point ramp in `SchoolitySpace`: card padding, page gutters and row insets read from it, so a row does not invent its own rhythm.
- A field's resting border is `--field-line`, at least 3:1 against the surface around it, and focus still draws the ink outline. The iPhone raises its login and select field borders for the same reason.
- A row that opens another screen is announced as a link, and each point of the grade history is its own VoiceOver element.
- Workspace search opens from the header or with `Command-K` (Control-K on Windows), reads only data already in page memory, and never asks the district for anything. A result opens its course, class, message or document, and a message result also narrows the inbox to it. On iPhone the inbox and document lists carry a search field over the rows already loaded.
- Only the gradebook uses the top status toast, and it names the gradebook. Every other section shows its own placeholder and disabled refresh instead of a second status.
- The iPhone reads every text and glyph size from `SchoolityText`, including an icon scale for chevrons; no view names a font directly.
- Native grouped lists organize preferences, records, the inbox, documents, account, the gradebook and a course. Avoid repeated nested panels, prominent shadows, and duplicated headers.
- An inbox message opens its own screen: its sender and date above the subject, then the message text and its attachments. A link the district wrote into the message opens in the browser, drawn in blue and underlined so it reads as a link; a label the body no longer contains becomes a link row so the address is never lost. The inbox row keeps only the subject and sender, so reading a message is a push, never a disclosure.
- The iPhone draws its chrome with the system: a course, a record and a section row are native list links; navigation and tab bars, toolbars, menus, sheets and empty states are the platform's own, so iOS 26 supplies their Liquid Glass. A primary action is one filled capsule whose label is chosen for contrast with its fill, because the system's tinted glass painted its fill and its label with the same tint and hid a filled action in Dark Mode. The app adds glass of its own only to the failure card that floats above a section's content.
- Interactive web course rows lift subtly on hover. Preserve reduced-motion support and immediate keyboard feedback.

## Screens

Gradebook: compact summary, reporting-period selection, courses, and the existing web recent-assignment sidebar. Both surfaces carry the same summary and recent assignments; iOS presents them as card rows where the web places a sidebar, and tapping a recent assignment opens its course with that assignment already expanded and in view. Its summary is the website's flat panel: a grade ring beside the exact average and the course count. The signed-in iOS canvas is the system's grouped background with secondary grouped panels, so Light, Dark and Increase Contrast follow iOS.

Course: clear grade heading, assignments/breakdown control, grade history, and hypothetical editing only in Assignments. On both surfaces a category's points come from the district's gradebook calculation summary when it sends them and counts at least the listed work, and otherwise count every assignment in it; a scaled assignment counts its unscaled score, the figure the district's grade calculation uses. Its percentage is those points over its points possible, so extra credit can push it past 100%, and the Total row sums the categories' points. Points the summary counts but the assignment list omits become one "Hidden Assignment X / 0" row at the top of the list per category, in the district's category order, so the hidden work is visible and the figures add up; a summary that counts less than the list is behind the list's scores, so the listed work stands. Both surfaces put the district's school grade beside the Schoolity estimate; the estimate is the weight average of the categories' percentages, and a hypothetical score moves it from the district's totals by the points the student changes. Every workspace screen keeps the website's refresh control, count badges, loading placeholders, dismissible failures, and the privacy connection-details disclosure.

Records and account: reuse the same surface, row spacing, icon treatment, and heading scale. All district-provided information remains available.

## Voice and verification

Use short factual labels: Gradebook, School grade, Course History, Add hypothetical score. Preserve the district's content. Test fixtures use synthetic student records outside production; they are not product claims.

Review the web at 1440, 1024, 768, 390, and 320 pixels, including light/dark and signed-in/out states. Review iOS simulator screenshots in light mode and Dark Mode at accessibility text size. The design-taste marketing-page checks may flag missing heroes, full-screen sections, or staged effects; those do not apply to a working student dashboard and must be reported separately from functional accessibility or overflow defects.
