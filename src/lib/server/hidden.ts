import type { GradeData, Task } from "../model";
import { object, rows, string } from "../portal-data.ts";

// A district assignment is hidden when a visibility field says so or its note
// marks it hidden. Hidden work is shown with a Hidden tag and kept out of the
// estimate, because the district has not published its score yet.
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

/// Mark the parsed courses' hidden assignments from the district payload. The
/// shared parser keeps a course's scores but not the district's visibility
/// markers, so this reads them from the payload it was parsed from.
export function withHiddenAssignments(
  book: GradeData,
  payload: unknown,
): GradeData {
  const raw = object(payload);
  const gradebook = object(raw.traditionalGradebook ?? payload);
  const courses = rows(gradebook.courses);
  if (!courses.length) return book;
  return {
    ...book,
    courses: book.courses.map((course, index) => {
      const marks = rows(object(courses[index]).marks);
      const assignments = rows(object(marks[0] ?? {}).assignments);
      if (!assignments.some(isHidden)) return course;
      return {
        ...course,
        assignments: course.assignments.map((task: Task, taskIndex) =>
          isHidden(assignments[taskIndex] ?? {})
            ? { ...task, hidden: true }
            : task,
        ),
      };
    }),
  };
}
