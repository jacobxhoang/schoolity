import { test } from "node:test";
import assert from "node:assert/strict";
import { calculate, trend, type Course } from "../src/lib/model.ts";
import { grades } from "../src/lib/portal-data.ts";
import { withDistrictGradebook } from "../src/lib/district-gradebook.ts";
const course: Course = {
  id: "test",
  name: "Test",
  teacher: "",
  room: "",
  period: "",
  official: null,
  categories: [
    { name: "Practice", weight: 30 },
    { name: "Exam", weight: 70 },
  ],
  assignments: [
    {
      id: "a",
      title: "a",
      category: "Practice",
      earned: 20,
      possible: 20,
      due: "",
    },
    {
      id: "b",
      title: "b",
      category: "Exam",
      earned: 40,
      possible: 50,
      due: "",
    },
  ],
};
test("weighted category results are calculated independently of assignment sizes", () =>
  assert.equal(calculate(course), 86));
test("ungraded assignments do not lower a grade", () =>
  assert.equal(
    calculate({
      ...course,
      assignments: [
        ...course.assignments,
        {
          id: "new",
          title: "",
          category: "Exam",
          earned: null,
          possible: 100,
          due: "",
        },
      ],
    }),
    86,
  ));
test("empty categories redistribute active weights", () =>
  assert.equal(
    calculate({ ...course, assignments: [course.assignments[0]] }),
    100,
  ));
test("excluded assignments do not contribute", () =>
  assert.equal(
    calculate({
      ...course,
      assignments: [
        course.assignments[0],
        { ...course.assignments[1], excluded: true },
      ],
    }),
    100,
  ));
test("zero earned is a grade rather than missing data", () =>
  assert.equal(
    calculate({
      ...course,
      assignments: [{ ...course.assignments[0], earned: 0 }],
    }),
    0,
  ));
test("points grading includes zero-denominator extra credit", () =>
  assert.ok(
    Math.abs(
      calculate({
        categories: [],
        assignments: [
          course.assignments[0],
          { ...course.assignments[0], earned: 2, possible: 0 },
        ],
      })! - 110,
    ) < 1e-9,
  ));
test("no graded points produces no grade", () =>
  assert.equal(calculate({ categories: [], assignments: [] }), null));
test("mobile JSON mapping preserves term zero and missing scores", () => {
  const result = grades({
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 12,
        marks: [
          {
            calculatedScoreRaw: 0,
            assignments: [
              { gradebookID: 1, point: 0, pointPossible: 10 },
              { gradebookID: 2, pointPossible: 10 },
              { gradebookID: 3, pointPossible: 0, scoreMaxValue: 50 },
              { gradebookID: 4, point: 5, pointPossible: 0, scoreMaxValue: 50 },
              { gradebookID: 5, points: "50 Points Possible" },
            ],
            gradeCalculationSummary: [],
          },
        ],
      },
    ],
  });
  assert.equal(result.currentTerm, 0);
  assert.equal(result.courses[0].official, 0);
  assert.equal(result.courses[0].assignments[0].earned, 0);
  assert.equal(result.courses[0].assignments[1].earned, null);
  assert.equal(result.courses[0].assignments[2].possible, 50);
  assert.equal(result.courses[0].assignments[3].possible, 0);
  assert.equal(result.courses[0].assignments[4].possible, 50);
});
test("hidden assignments are detected but kept out of the estimate", () => {
  const payload = {
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [
          {
            calculatedScoreRaw: 100,
            gradeCalculationSummary: [],
            assignments: [
              { gradebookID: 1, point: 10, pointPossible: 10 },
              {
                gradebookID: 2,
                points: "10 Points Possible",
                notes: "(Hidden)",
              },
              { gradebookID: 3, point: 0, pointPossible: 10, hidden: true },
            ],
          },
        ],
      },
    ],
  };
  const book = withDistrictGradebook(grades(payload), payload);
  const tasks = book.courses[0].assignments;
  assert.equal(tasks[0].hidden, undefined);
  assert.equal(tasks[1].hidden, true);
  assert.equal(tasks[2].hidden, true);
  assert.equal(calculate(book.courses[0]), 100);
});
test("a scaled assignment counts its unscaled points like the district", () => {
  const payload = {
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [
          {
            calculatedScoreRaw: 97.8,
            gradeCalculationSummary: [
              {
                type: "Assessments",
                weight: "90",
                points: "40.00",
                pointsPossible: "41.00",
              },
              {
                type: "Homework/Learning Activities",
                weight: "10",
                points: "15.00",
                pointsPossible: "15.00",
              },
            ],
            assignments: [
              {
                gradebookID: 1,
                measure: "SAQ 1",
                type: "Assessments",
                point: 3,
                pointPossible: 3,
              },
              {
                gradebookID: 2,
                measure: "SAQ 2",
                type: "Assessments",
                point: 3,
                pointPossible: 3,
              },
              {
                gradebookID: 3,
                measure: "SAQ 3",
                type: "Assessments",
                point: 2,
                pointPossible: 3,
              },
              {
                gradebookID: 4,
                measure: "Chapter Test",
                type: "Assessments",
                point: 48,
                pointPossible: 50,
                scoreCalValue: 32,
                scoreMaxValue: 32,
              },
              {
                gradebookID: 5,
                measure: "Homework",
                type: "Homework/Learning Activities",
                point: 15,
                pointPossible: 15,
              },
            ],
          },
        ],
      },
    ],
  };
  const book = withDistrictGradebook(grades(payload), payload);
  const course = book.courses[0];
  assert.equal(course.assignments[3].title, "Chapter Test");
  assert.equal(course.assignments[3].earned, 32);
  assert.equal(course.assignments[3].possible, 32);
  // The listed points add up to the district's own category totals, so no
  // work is missing and no discrepancy row is needed.
  assert.equal(course.assignments.length, 5);
  assert.ok(
    Math.abs(calculate(course)! - (0.1 * 100 + 0.9 * (40 / 41) * 100)) < 1e-9,
  );
});
test("a district summary behind the list leaves the listed work standing", () => {
  const payload = {
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [
          {
            gradeCalculationSummary: [
              {
                type: "Assessments",
                weight: "90",
                points: "40.00",
                pointsPossible: "42.00",
              },
              {
                type: "Homework",
                weight: "10",
                points: "15.00",
                pointsPossible: "15.00",
              },
            ],
            assignments: [
              {
                gradebookID: 1,
                measure: "SAQ 1",
                type: "Assessments",
                point: 3,
                pointPossible: 3,
              },
              {
                gradebookID: 2,
                measure: "SAQ 2",
                type: "Assessments",
                point: 3,
                pointPossible: 3,
              },
              {
                gradebookID: 3,
                measure: "SAQ 3",
                type: "Assessments",
                point: 2,
                pointPossible: 3,
              },
              {
                gradebookID: 4,
                measure: "Chapter Test",
                type: "Assessments",
                point: 48,
                pointPossible: 50,
              },
              {
                gradebookID: 5,
                measure: "Homework",
                type: "Homework",
                point: 15,
                pointPossible: 15,
              },
            ],
          },
        ],
      },
    ],
  };
  const book = withDistrictGradebook(grades(payload), payload);
  const course = book.courses[0];
  // The district's summary (40 / 42) is behind the list (56 / 59), so the
  // listed work stands: the breakdown, the list and the estimate add up.
  assert.equal(course.categories[0].points, undefined);
  assert.equal(course.categories[1].points, 15);
  assert.equal(course.assignments.length, 5);
  assert.equal(course.assignments[3].earned, 48);
  assert.ok(
    Math.abs(calculate(course)! - (0.1 * 100 + 0.9 * (56 / 59) * 100)) < 1e-9,
  );
});
test("an ungraded assignment's points possible stays out of the district comparison", () => {
  const payload = {
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [
          {
            gradeCalculationSummary: [
              {
                type: "Homework",
                weight: "100",
                points: "15.00",
                pointsPossible: "15.00",
              },
            ],
            assignments: [
              {
                gradebookID: 1,
                measure: "Done",
                type: "Homework",
                point: 15,
                pointPossible: 15,
              },
              {
                gradebookID: 2,
                measure: "Not yet",
                type: "Homework",
                points: "10 Points Possible",
              },
            ],
          },
        ],
      },
    ],
  };
  const book = withDistrictGradebook(grades(payload), payload);
  const course = book.courses[0];
  // The summary counts the graded work (15 / 15); the ungraded 10 points
  // possible does not push the summary behind the list.
  assert.equal(course.categories[0].points, 15);
  assert.equal(course.categories[0].possible, 15);
  assert.equal(course.assignments.length, 2);
});
test("the district's letter grade is kept as it reports it", () => {
  const result = grades({
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [
          {
            calculatedScoreRaw: 91.5,
            calculatedScoreString: "A-",
            assignments: [],
            gradeCalculationSummary: [],
          },
        ],
      },
    ],
  });
  assert.equal(result.courses[0].official, 91.5);
  assert.equal(result.courses[0].officialLetter, "A-");
  const missing = grades({
    reportingPeriod: { index: 0 },
    reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
    courses: [
      {
        courseID: 1,
        marks: [{ calculatedScoreRaw: 80, assignments: [] }],
      },
    ],
  });
  assert.equal(missing.courses[0].officialLetter, undefined);
});
test("missing reporting period cannot masquerade as a valid gradebook", () =>
  assert.throws(() => grades({}), /reporting period/));

const districtPayload = {
  reportingPeriod: { index: 0 },
  reportingPeriods: [{ index: 0, gradePeriod: "Fall" }],
  courses: [
    {
      courseID: 1,
      marks: [
        {
          calculatedScoreRaw: 79,
          gradeCalculationSummary: [
            {
              type: "Tests",
              weight: "70",
              points: "70.00",
              pointsPossible: "70.00",
            },
            {
              type: "Practice",
              weight: "30",
              points: "30.00",
              pointsPossible: "100.00",
            },
          ],
          assignments: [
            {
              gradebookID: 1,
              measure: "Unit 1",
              type: "Tests",
              point: "60.00",
              pointPossible: "70.00",
            },
            {
              gradebookID: 2,
              measure: "Warm-up",
              type: "Practice",
              point: "30.00",
              pointPossible: "100.00",
            },
          ],
        },
      ],
    },
  ],
};
const districtCourse = () => {
  const book = withDistrictGradebook(grades(districtPayload), districtPayload);
  return book.courses[0];
};
test("district category totals set the estimate and name the work they hide", () => {
  const value = districtCourse();
  assert.deepEqual(
    value.categories.map((category) => [category.points, category.possible]),
    [
      [70, 70],
      [30, 100],
    ],
  );
  const tasks = value.assignments;
  assert.equal(tasks.length, 3);
  assert.equal(tasks[0].id, "hidden-1-Tests");
  assert.equal(tasks[0].title, "Hidden Assignment");
  assert.equal(tasks[0].category, "Tests");
  assert.equal(tasks[0].earned, 10);
  assert.equal(tasks[0].hidden, true);
  assert.equal(tasks[1].title, "Unit 1");
  assert.equal(tasks[2].title, "Warm-up");
  assert.ok(Math.abs(calculate(value)! - 79) < 1e-9);
  assert.deepEqual(
    trend(value).map((point) => Math.round(point * 1e6) / 1e6),
    [100, 79],
  );
});
test("a hypothetical score moves the estimate from the district's totals", () => {
  const value = districtCourse();
  const edited = {
    ...value,
    assignments: value.assignments.map((task) =>
      task.title === "Unit 1" ? { ...task, earned: 35 } : task,
    ),
  };
  // Tests: 70 + (35 - 60) = 45 over 70, so the estimate falls from 79 to 54.
  assert.ok(Math.abs(calculate(edited, value)! - 54) < 1e-9);
  assert.ok(Math.abs(calculate(value)! - 79) < 1e-9);
});

test("grade history matches each prefix in both grading modes", () => {
  const examples = [
    { earned: 2, possible: 0, category: "Practice" },
    { earned: 9, possible: 10, category: "Practice" },
    { earned: 7, possible: 10, category: "Exam" },
    { earned: 100, possible: 100, category: "Other" },
    { earned: 0, possible: 4, category: "Exam" },
    { earned: 6, possible: -1, category: "Exam" },
    { earned: Infinity, possible: 4, category: "Exam" },
  ];
  const assignments = examples.map((task, index) => ({
    ...task,
    id: String(index),
    title: "Sample assignment",
    due: `2026-10-${String(index + 1).padStart(2, "0")}`,
  }));
  for (const categories of [course.categories, []]) {
    const example = { ...course, categories, assignments };
    const expected = assignments.map((_, index) => {
      const prefix = assignments.slice(0, index + 1);
      return calculate({ ...example, assignments: prefix }) ?? 0;
    });
    assert.deepEqual(trend(example), expected);
  }
});
