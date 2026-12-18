import type { Category, GradeData, Task } from "./model";
import { displayText, number, object, rows, string } from "./portal-data.ts";

// A district assignment is hidden when a visibility field says so or its note
// marks it hidden. Hidden work carries a Hidden tag and is never scored here,
// because the district has not published its score yet.
export function isHidden(assignment: Record<string, unknown>): boolean {
  if (/\bhidden\b/i.test(string(assignment.notes))) return true;
  for (const key of [
    "hidden",
    "isHidden",
    "hideScore",
    "hideFromStudent",
    "hiddenFromStudent",
  ]) {
    if (
      assignment[key] === true ||
      string(assignment[key]).toLowerCase() === "true"
    )
      return true;
  }
  return false;
}

type CategoryTotal = { points: number; possible: number };

/// A district figure as a number; its summary may send "343.50" as text.
function districtNumber(
  row: Record<string, unknown>,
  keys: string[],
): number | null {
  for (const key of keys) {
    const value = row[key];
    if (value === null || value === undefined || value === "") continue;
    const parsed =
      typeof value === "number"
        ? value
        : number(string(value).replace(",", "."));
    if (parsed !== null) return parsed;
  }
  return null;
}

/// The district's own points for each course's categories, in the district's
/// course order. Its gradebook calculation summary counts work the assignment
/// list omits, so these totals are the only complete figures.
function categoryTotals(payload: unknown): Map<string, CategoryTotal>[] {
  const raw = object(payload);
  const gradebook = object(raw.traditionalGradebook ?? payload);
  return rows(gradebook.courses).map((course) => {
    const mark = rows(course.marks)[0] ?? {};
    const totals = new Map<string, CategoryTotal>();
    for (const summary of rows(mark.gradeCalculationSummary)) {
      const name = displayText(summary.type).trim();
      if (!name || name.toUpperCase() === "TOTAL") continue;
      const points = districtNumber(summary, [
        "points",
        "pointsEarned",
        "earned",
        "score",
      ]);
      const possible = districtNumber(summary, [
        "pointsPossible",
        "possiblePoints",
        "possible",
      ]);
      if (points === null || possible === null) continue;
      totals.set(name.toLowerCase(), { points, possible });
    }
    return totals;
  });
}

/// The hidden assignments of each course, in the district's assignment
/// order. The parser keeps a course's scores but not the district's
/// visibility markers, so these are read from the payload it was parsed from.
function hiddenAssignments(payload: unknown): number[][] {
  const raw = object(payload);
  const gradebook = object(raw.traditionalGradebook ?? payload);
  return rows(gradebook.courses).map((course) => {
    const assignments = rows(rows(course.marks)[0]?.assignments);
    return assignments.flatMap((assignment, index) =>
      isHidden(assignment) ? [index] : [],
    );
  });
}

/// Add what the shared parser cannot see: the district's hidden assignment
/// flags, its own category totals, and the work those totals count but the
/// assignment list omits.
export function withDistrictGradebook(
  book: GradeData,
  payload: unknown,
): GradeData {
  const hidden = hiddenAssignments(payload);
  const totals = categoryTotals(payload);
  return {
    ...book,
    courses: book.courses.map((course, index) => {
      const positions = new Set(hidden[index] ?? []);
      const summary = totals[index] ?? new Map<string, CategoryTotal>();
      const categories = course.categories.map((category) => {
        const found = summary.get(category.name.trim().toLowerCase());
        return found
          ? { ...category, points: found.points, possible: found.possible }
          : category;
      });
      const assignments = course.assignments.map((task, taskIndex) =>
        positions.has(taskIndex) ? { ...task, hidden: true } : task,
      );
      return {
        ...course,
        categories,
        assignments: [
          ...missingAssignments(course.id, categories, assignments),
          ...assignments,
        ],
      };
    }),
  };
}

/// One row per category whose district total differs from the list: the work
/// the district counts but the list omits is a "Hidden Assignment X / 0" row,
/// and work the list shows but the district counts less of is a "Not Counted"
/// row with negative points. Either row heads the list, so the figures add up.
function missingAssignments(
  courseID: string,
  categories: Category[],
  assignments: Task[],
): Task[] {
  const missing: Task[] = [];
  for (const category of categories) {
    const { points, possible } = category;
    if (points === undefined || possible === undefined) continue;
    let earned = 0;
    let visible = 0;
    for (const task of assignments) {
      if (task.category !== category.name || task.excluded) continue;
      if (!Number.isFinite(task.possible) || task.possible < 0) continue;
      earned += Number.isFinite(task.earned ?? Number.NaN)
        ? (task.earned ?? 0)
        : 0;
      visible += task.possible;
    }
    const earnedGap = points - earned;
    const possibleGap = possible - visible;
    if (Math.abs(earnedGap) <= 0.0001 && Math.abs(possibleGap) <= 0.0001)
      continue;
    const notCounted = earnedGap < -0.0001 || possibleGap < -0.0001;
    missing.push({
      id: `hidden-${courseID}-${category.name}`,
      title: notCounted ? "Not Counted" : "Hidden Assignment",
      category: category.name,
      earned: notCounted ? earnedGap : Math.max(0, earnedGap),
      possible: notCounted ? possibleGap : Math.max(0, possibleGap),
      due: "",
      hidden: true,
      ...(notCounted ? { notCounted: true } : {}),
    });
  }
  return missing;
}
