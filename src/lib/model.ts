export interface Task {
  id: string;
  title: string;
  category: string;
  earned: number | null;
  possible: number;
  due: string;
  excluded?: boolean;
  hypothetical?: boolean;
  hidden?: boolean;
  /// The district's grade calculation counts less than the listed work, so
  /// the row that accounts for the difference is shown as not counted.
  notCounted?: boolean;
  emptyPossible?: boolean;
}
export interface Category {
  name: string;
  weight: number;
  /// The district's own points for this category, from its gradebook
  /// calculation summary; the app otherwise counts the assignments in it.
  points?: number;
  possible?: number;
}
export interface Course {
  id: string;
  name: string;
  teacher: string;
  room: string;
  period: string;
  official: number | null;
  categories: Category[];
  assignments: Task[];
}
export interface Term {
  id: number;
  name: string;
}
export interface GradeData {
  courses: Course[];
  terms: Term[];
  currentTerm: number;
}
export interface Profile {
  name: string;
  school: string;
  grade: string;
  studentId?: string;
}
export interface ScheduleClass {
  id: string;
  title: string;
  teacher: string;
  room: string;
  period: string;
  meetingDays?: string;
}
export interface ScheduleTerm {
  id: number;
  name: string;
  beginDate?: string;
  endDate?: string;
  classes: ScheduleClass[];
}
export interface ScheduleData {
  terms: ScheduleTerm[];
  currentTerm: number;
}
export interface EventItem {
  bodyParts?: { text: string; href?: string }[];
  author?: string;
  id?: string;
  filename?: string;
  attachments?: { id: string; filename: string }[];
  title: string;
  detail: string;
  date: string;
}

type Points = { earned: number; possible: number };

function isGraded(task: Task): task is Task & { earned: number } {
  return (
    !task.excluded &&
    !task.hidden &&
    !task.emptyPossible &&
    task.earned !== null &&
    Number.isFinite(task.earned) &&
    Number.isFinite(task.possible) &&
    task.possible >= 0
  );
}

/// The district's own points for a category, when its gradebook calculation
/// summary sends a usable percentage. Extra credit can push a district's
/// points past its points possible, and that stands.
function districtPoints(category: Category): Points | null {
  const { points, possible } = category;
  if (points === undefined || possible === undefined) return null;
  if (!Number.isFinite(points) || !Number.isFinite(possible)) return null;
  return possible > 0 ? { earned: points, possible } : null;
}

/// Every graded assignment's points, summed per category.
function categoryPoints(assignments: Task[]): Map<string, Points> {
  const sums = new Map<string, Points>();
  for (const task of assignments) {
    if (!isGraded(task)) continue;
    const points = sums.get(task.category) ?? { earned: 0, possible: 0 };
    points.earned += task.earned;
    points.possible += task.possible;
    sums.set(task.category, points);
  }
  return sums;
}

function gradeAccumulator(
  categories: Category[],
  baseline: Pick<Course, "assignments">,
) {
  const weighted = categories.some((category) => category.weight > 0);
  const total: Points = { earned: 0, possible: 0 };
  const byCategory = new Map<string, Points>();
  // A district total already counts its baseline, so a scenario moves it by
  // the difference the student makes, category by category.
  const start = categoryPoints(baseline.assignments);
  return {
    add(task: Task) {
      if (!isGraded(task)) return;
      if (!weighted) {
        total.earned += task.earned;
        total.possible += task.possible;
        return;
      }
      const points = byCategory.get(task.category) ?? {
        earned: 0,
        possible: 0,
      };
      points.earned += task.earned;
      points.possible += task.possible;
      byCategory.set(task.category, points);
    },
    score(): number | null {
      if (!weighted) {
        const { earned, possible } = total;
        return possible > 0 ? (earned / possible) * 100 : null;
      }
      let result = 0;
      let weight = 0;
      for (const category of categories) {
        if (!(category.weight > 0) || !Number.isFinite(category.weight))
          continue;
        const district = districtPoints(category);
        const before = start.get(category.name) ?? { earned: 0, possible: 0 };
        const after = byCategory.get(category.name) ?? {
          earned: 0,
          possible: 0,
        };
        // A district total counts work this list cannot see, such as hidden
        // or dropped assignments, so it is the base the scenario moves from.
        const points = district
          ? {
              earned: district.earned + after.earned - before.earned,
              possible: district.possible + after.possible - before.possible,
            }
          : after;
        if (points.possible > 0) {
          result += (points.earned / points.possible) * category.weight;
          weight += category.weight;
        }
      }
      return weight > 0 ? (result / weight) * 100 : null;
    },
  };
}

export function calculate(
  course: Pick<Course, "assignments" | "categories">,
  baseline?: Pick<Course, "assignments">,
): number | null {
  const grade = gradeAccumulator(course.categories, baseline ?? course);
  for (const task of course.assignments) grade.add(task);
  return grade.score();
}
export function letter(score: number | null): string {
  if (score === null) return "—";
  return score >= 90
    ? "A"
    : score >= 80
      ? "B"
      : score >= 70
        ? "C"
        : score >= 60
          ? "D"
          : "F";
}
export function percentage(score: number | null): string {
  return score === null ? "—" : `${score.toFixed(2)}%`;
}
export function trend(
  course: Course,
  baseline?: Pick<Course, "assignments">,
): number[] {
  const ordered = course.assignments
    .filter(
      (a) => a.earned !== null && !a.excluded && !a.hidden && !a.emptyPossible,
    )
    .toSorted((a, b) => {
      const first = Date.parse(a.due),
        second = Date.parse(b.due);
      return Number.isFinite(first) && Number.isFinite(second)
        ? first - second
        : 0;
    });
  const grade = gradeAccumulator(course.categories, baseline ?? course);
  return ordered.map((task) => {
    grade.add(task);
    return grade.score() ?? 0;
  });
}
