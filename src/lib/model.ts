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
  emptyPossible?: boolean;
}
export interface Category {
  name: string;
  weight: number;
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

function gradeAccumulator(categories: Category[]) {
  const weighted = categories.some((category) => category.weight > 0);
  const total: Points = { earned: 0, possible: 0 };
  const byCategory = new Map<string, Points>();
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
        const points = byCategory.get(category.name);
        if (points && points.possible > 0 && category.weight > 0) {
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
): number | null {
  const grade = gradeAccumulator(course.categories);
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
export function trend(course: Course): number[] {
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
  const grade = gradeAccumulator(course.categories);
  return ordered.map((task) => {
    grade.add(task);
    return grade.score() ?? 0;
  });
}
