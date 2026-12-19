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

/// The graded assignments' points in a category, counted the way the
/// district's gradebook counts them: excluded work does not count, and an
/// ungraded assignment's points possible is not part of the category yet.
function listedPoints(category: string, assignments: Task[]): CategoryTotal {
  let points = 0;
  let possible = 0;
  for (const task of assignments) {
    if (task.category !== category || task.excluded) continue;
    if (task.earned === null || !Number.isFinite(task.earned)) continue;
    if (!Number.isFinite(task.possible) || task.possible < 0) continue;
    points += task.earned;
    possible += task.possible;
  }
  return { points, possible };
}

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
      const assignments = course.assignments.map((task, taskIndex) =>
        positions.has(taskIndex) ? { ...task, hidden: true } : task,
      );
      const categories = course.categories.map((category) => {
        const found = summary.get(category.name.trim().toLowerCase());
        if (!found) return category;
        // The district's summary counts hidden work the list omits. When it
        // counts less than the list, the summary is behind the list's scores,
        // so the listed work stands and the figures add up on their own.
        const listed = listedPoints(category.name, assignments);
        return found.points >= listed.points - 0.005 &&
          found.possible >= listed.possible - 0.005
          ? { ...category, points: found.points, possible: found.possible }
          : category;
      });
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

/// Points the district's summary counts but its assignment list omits become
/// one "Hidden Assignment X / 0" row per category, so the hidden work shows
/// and the figures add up.
function missingAssignments(
  courseID: string,
  categories: Category[],
  assignments: Task[],
): Task[] {
  const missing: Task[] = [];
  for (const category of categories) {
    const { points, possible } = category;
    if (points === undefined || possible === undefined) continue;
    const listed = listedPoints(category.name, assignments);
    const earnedGap = points - listed.points;
    const possibleGap = possible - listed.possible;
    if (earnedGap <= 0.0001 && possibleGap <= 0.0001) continue;
    missing.push({
      id: `hidden-${courseID}-${category.name}`,
      title: "Hidden Assignment",
      category: category.name,
      earned: Math.max(0, earnedGap),
      possible: Math.max(0, possibleGap),
      due: "",
      hidden: true,
    });
  }
  return missing;
}
