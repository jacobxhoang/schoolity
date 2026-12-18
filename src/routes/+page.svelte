<script lang="ts">
  import { onMount, untrack, tick } from "svelte";
  import { fly } from "svelte/transition";
  let reducedMotion = $state(false);
  import {
    readGradeCache,
    saveGradeCache,
    clearGradeCache,
  } from "$lib/grade-cache";
  import {
    readStudentName,
    saveStudentName,
    clearStudentName,
  } from "$lib/student-name-cache";
  import GradeSummary from "$lib/GradeSummary.svelte";
  import SelectMenu from "$lib/SelectMenu.svelte";
  import { HistorySubjectCache } from "$lib/history-subject-cache";
  import StudentRecords from "$lib/StudentRecords.svelte";
  import {
    readRecords,
    type RecordPage,
    type SubjectDetails,
  } from "$lib/records";
  import {
    requestPortal,
    requestWorkspacePortal,
    RequestFailure,
  } from "$lib/portal-request";
  import { readLocation, courseLocation, scoreChange } from "$lib/workspace";
  let {
    data: sessionData,
  }: {
    data: {
      authenticated: boolean;
      cacheIdentity?: string | null;
      signInError?: string;
      retrySavedSignIn?: boolean;
    };
  } = $props();
  let cacheIdentity = untrack(() => sessionData.cacheIdentity ?? null);
  let authenticated = $state(untrack(() => sessionData.authenticated));
  import Icon from "$lib/Icon.svelte";
  import Trend from "$lib/Trend.svelte";
  import {
    calculate,
    letter,
    percentage,
    trend,
    type Course,
    type GradeData,
    type EventItem,
    type Profile,
    type ScheduleData,
  } from "$lib/model";
  import {
    grades,
    profile,
    events,
    schedule as readSchedule,
  } from "$lib/portal-data";
  import { withDistrictGradebook } from "$lib/district-gradebook";
  import "./tokens.css";
  import "./app.css";
  import "./login.css";
  import "./workspace.css";
  const navigation = [
    { id: "grades", label: "Gradebook" },
    { id: "schedule", label: "Schedule" },
    { id: "attendance", label: "Attendance" },
    { id: "history", label: "Course History" },
    { id: "student", label: "Student Info" },
    { id: "mail", label: "Inbox" },
    { id: "documents", label: "Documents" },
  ];
  // One nav model, grouped the way the phone groups it: work first, records,
  // then messages. Section ids are unchanged, so routing stays as it was.
  const navGroups: { label: string; items: typeof navigation }[] = [
    {
      label: "",
      items: navigation.filter((item) =>
        ["grades", "schedule"].includes(item.id),
      ),
    },
    {
      label: "Records",
      items: navigation.filter((item) =>
        ["student", "attendance", "history", "documents"].includes(item.id),
      ),
    },
    {
      label: "Messages",
      items: navigation.filter((item) => item.id === "mail"),
    },
  ];
  const indexRows = [
    {
      name: "Gradebook",
      detail: "Courses, assignments and estimates",
    },
    {
      name: "Schedule",
      detail: "Terms, classes and rooms",
    },
    {
      name: "Records",
      detail: "Student info, attendance, course history",
    },
    {
      name: "Messages",
      detail: "Inbox and document downloads",
    },
  ];
  let tab = $state("grades"),
    data = $state<GradeData>({ courses: [], terms: [], currentTerm: 0 }),
    person = $state<Profile>({
      name: "",
      school: "Anoka-Hennepin",
      grade: "",
    }),
    profileLoading = $state(true),
    busy = $state(untrack(() => sessionData.authenticated)),
    error = $state(""),
    errorTitle = $state("School data could not be refreshed"),
    loadingSection = $state<Record<string, boolean>>({}),
    sectionFailures = $state<Record<string, string>>({}),
    searchOpen = $state(false),
    searchQuery = $state(""),
    undoReset = $state<{ courseId: string; course: Course } | null>(null),
    notice = $state("");
  let selected = $state<string | null>(null),
    mobileMenu = $state(false),
    privacyOpen = $state(false),
    accountOpen = $state(false),
    inboxFilter = $state(""),
    theme = $state<"light" | "dark" | null>(null),
    systemDark = $state(false);
  const dark = $derived(theme === null ? systemDark : theme === "dark");
  let isMobile = $state(false),
    showPassword = $state(false);
  let lastRefresh = $state<number | null>(null),
    refreshTimes = $state<Record<string, number>>({}),
    retryAction = $state<null | (() => Promise<void>)>(null);
  let sidebar = $state<HTMLElement>(),
    mainContent = $state<HTMLElement>();
  let username = $state(""),
    password = $state(""),
    rememberSignIn = $state(false),
    loginBusy = $state(false),
    restoring = $state(false),
    initialRestore = $state(
      untrack(
        () => !sessionData.authenticated && !!sessionData.retrySavedSignIn,
      ),
    ),
    loginError = $state(untrack(() => sessionData.signInError ?? "")),
    hypothetical = $state(false);
  const openingWorkspace = $derived(
    !authenticated && (initialRestore || restoring),
  );
  let edits = $state<Record<string, Course>>({}),
    scoreDrafts = $state<Record<string, string>>({}),
    resourceData = $state<Record<string, EventItem[]>>({}),
    schedule = $state<ScheduleData>({ terms: [], currentTerm: 0 });
  let generation = 0;
  const resourceLoads = new Map<string, Promise<void>>();
  const resourceFailures = new Map<string, string>();
  const subjectCache = new HistorySubjectCache();
  let recordPages = $state<Record<string, RecordPage>>({});
  const recordResources = ["student", "history", "attendance"];
  const searchableResources = ["schedule", "mail", "documents"];
  const remoteResources = [...searchableResources, ...recordResources];
  const activeCourse = $derived(
    selected
      ? ((hypothetical ? edits[selected] : undefined) ??
          data.courses.find((c) => c.id === selected))
      : undefined,
  );
  const startingCourse = $derived(data.courses.find((c) => c.id === selected));
  const baselineEstimate = $derived(
    startingCourse ? calculate(startingCourse) : null,
  );
  const currentEstimate = $derived(
    activeCourse ? calculate(activeCourse, startingCourse) : null,
  );
  const categoryOptions = $derived(
    activeCourse
      ? [
          ...new Set(
            [
              ...activeCourse.categories.map((c) => c.name),
              ...activeCourse.assignments.map((a) => a.category),
            ].filter(Boolean),
          ),
        ]
      : [],
  );
  const scenarioAnnouncement = $derived(
    hypothetical
      ? "Hypothetical estimate: " +
          percentage(currentEstimate) +
          ". " +
          scoreChange(currentEstimate, baselineEstimate)
      : "",
  );
  const refreshLabel = $derived(
    lastRefresh
      ? "Last updated " +
          new Date(lastRefresh).toLocaleTimeString([], {
            hour: "numeric",
            minute: "2-digit",
          })
      : "Not yet loaded",
  );
  const scores = $derived(
    data.courses
      .map((c) => calculate(c))
      .filter((v): v is number => v !== null),
  );
  const average = $derived(
    scores.length ? scores.reduce((a, b) => a + b, 0) / scores.length : null,
  );
  const recentAssignments = $derived(
    data.courses
      .flatMap((c) => c.assignments.map((a) => ({ ...a, course: c })))
      .toSorted((a, b) => (Date.parse(b.due) || 0) - (Date.parse(a.due) || 0))
      .slice(0, 8),
  );
  const selectedScheduleTerm = $derived(
    schedule.terms.find((term) => term.id === schedule.currentTerm) ??
      schedule.terms[0],
  );
  const scheduleRecords: EventItem[] = $derived(
    (selectedScheduleTerm?.classes ?? []).map((course) => ({
      title: course.title,
      detail: [course.teacher, course.room ? `Room ${course.room}` : ""]
        .filter(Boolean)
        .join(" · "),
      date: [
        course.period ? `Period ${course.period}` : "",
        course.meetingDays ?? "",
      ]
        .filter(Boolean)
        .join(" · "),
    })),
  );
  const sectionBusy = $derived(busy || !!loadingSection[tab]);
  const shownRecords = $derived(
    tab === "schedule" ? scheduleRecords : (resourceData[tab] ?? []),
  );
  // The inbox loads its latest 50 messages at once, so the filter narrows what
  // already loaded instead of asking the district for the list again.
  const mailResults = $derived(
    (resourceData.mail ?? []).filter((item) => {
      const query = inboxFilter.trim().toLowerCase();
      if (!query) return true;
      return [item.title, item.author, item.date, item.detail].some((value) =>
        (value ?? "").toLowerCase().includes(query),
      );
    }),
  );
  type SearchResult = {
    id: string;
    kind: string;
    title: string;
    detail: string;
    section: string;
    courseId?: string;
  };
  // Search reads the workspace already in memory, so it never asks the district
  // for anything and works the moment a section has loaded.
  const searchIndex: SearchResult[] = $derived([
    ...data.courses.map((course) => ({
      id: "course:" + course.id,
      kind: "Course",
      title: course.name,
      detail: [course.teacher, course.room ? "Room " + course.room : ""]
        .filter(Boolean)
        .join(" · "),
      section: "grades",
      courseId: course.id,
    })),
    ...data.courses.flatMap((course) =>
      course.assignments
        .filter((assignment) => !assignment.hypothetical)
        .map((assignment) => ({
          id: "assignment:" + assignment.id,
          kind: "Assignment",
          title: assignment.title || "Untitled assignment",
          detail: [course.name, assignment.category]
            .filter(Boolean)
            .join(" · "),
          section: "grades",
          courseId: course.id,
        })),
    ),
    ...(resourceData.mail ?? []).map((item, index) => ({
      id: "mail:" + index,
      kind: "Message",
      title: item.title || "Untitled message",
      detail: [item.author ?? "Unknown sender", item.date]
        .filter(Boolean)
        .join(" · "),
      section: "mail",
    })),
    ...(resourceData.documents ?? []).map((item, index) => ({
      id: "document:" + index,
      kind: "Document",
      title: item.title,
      detail: [item.detail, item.date].filter(Boolean).join(" · "),
      section: "documents",
    })),
    ...schedule.terms.flatMap((term) =>
      term.classes.map((course) => ({
        id: "class:" + course.id,
        kind: "Class",
        title: course.title,
        detail: [
          course.teacher,
          course.period ? "Period " + course.period : "",
          course.room ? "Room " + course.room : "",
        ]
          .filter(Boolean)
          .join(" · "),
        section: "schedule",
      })),
    ),
  ]);
  const searchMatches: SearchResult[] = $derived.by(() => {
    const query = searchQuery.trim().toLowerCase();
    if (!query) return [];
    return searchIndex.filter((entry) =>
      (entry.title + " " + entry.detail).toLowerCase().includes(query),
    );
  });
  const searchResults: SearchResult[] = $derived(searchMatches.slice(0, 8));
  function openSearch() {
    searchQuery = "";
    searchOpen = true;
  }
  function closeSearch(restore = true) {
    searchOpen = false;
    if (restore)
      void tick().then(() => document.getElementById("search-toggle")?.focus());
  }
  async function openSearchResult(result: SearchResult) {
    closeSearch(false);
    const course = result.courseId
      ? data.courses.find((item) => item.id === result.courseId)
      : undefined;
    if (course) {
      openCourse(course);
      return;
    }
    await navigate(result.section);
    if (result.section === "mail") inboxFilter = result.title;
  }
  const dateLabel = (value: string) => {
    const d = new Date(value);
    return Number.isNaN(d.getTime())
      ? value
      : d.toLocaleDateString("en-US", { month: "short", day: "numeric" });
  };
  const clone = <T,>(value: T): T => JSON.parse(JSON.stringify(value)) as T;
  async function api(
    body: Record<string, unknown>,
    background = false,
  ): Promise<Record<string, unknown>> {
    const version = generation;
    try {
      return await requestWorkspacePortal(body);
    } catch (e) {
      if (
        e instanceof RequestFailure &&
        e.status === 401 &&
        body.action !== "login" &&
        version === generation &&
        !background
      ) {
        authenticated = false;
        clearWorkspace();
        loginError = e.message;
      }
      throw e;
    }
  }
  function schoolFromRecord(page: RecordPage | undefined): string {
    if (!page || page.kind !== "student") return "";
    for (const section of page.sections) {
      for (const field of section.fields) {
        if (field.label.toLowerCase().includes("school") && field.value) {
          return field.value;
        }
      }
    }
    return "";
  }

  async function loadProfile(version: number) {
    profileLoading = true;
    const response = await api(
      { action: "read", resource: "profile" },
      true,
    ).catch(() => null);
    if (version !== generation || !authenticated) return;
    profileLoading = false;
    if (response) {
      const next = profile(response.data);
      const identity =
        typeof response.cacheIdentity === "string"
          ? response.cacheIdentity
          : null;
      const name =
        next.name === "Student"
          ? identity === cacheIdentity
            ? person.name
            : ""
          : next.name;
      person = { ...next, name };
      if (name && next.name !== "Student") {
        try {
          saveStudentName(localStorage, identity, name);
        } catch {
          /* Storage unavailable. */
        }
      }
    }
    if (person.school !== "Your school") return;
    // Student Info can supply the school name when the profile omits it.
    if (!recordPages.student) await loadResource("student", "background");
    if (version !== generation || !authenticated) return;
    const school = schoolFromRecord(recordPages.student);
    if (school) person = { ...person, school };
  }

  async function load(term?: number) {
    const version = ++generation;
    resourceLoads.clear();
    busy = true;
    error = "";
    retryAction = null;
    void loadProfile(version);
    try {
      const g = await api({
        action: "read",
        resource: "grades",
        ...(term === undefined ? {} : { term }),
      });
      if (version !== generation || !authenticated) return;
      data = withDistrictGradebook(grades(g.data), g.data);
      if (typeof g.cacheIdentity === "string") cacheIdentity = g.cacheIdentity;
      lastRefresh = Date.now();
      try {
        saveGradeCache(localStorage, cacheIdentity, data, lastRefresh);
      } catch {
        /* Storage unavailable. */
      }
      if (selected && !data.courses.some((c) => c.id === selected)) {
        selected = null;
        hypothetical = false;
        notice =
          "This course is not available in the selected reporting period.";
      }
      applyLocation();
    } catch (e) {
      if (version === generation) {
        error =
          e instanceof Error
            ? e.message
            : "School data could not be loaded. Try again.";
        errorTitle = "Your gradebook could not be refreshed";
        retryAction = () => load(term);
      }
    } finally {
      if (version === generation) busy = false;
    }
  }
  function closeMenu(restore = true) {
    mobileMenu = false;
    if (restore)
      void tick().then(() =>
        document.getElementById("navigation-toggle")?.focus(),
      );
  }
  function applyLocation() {
    const state = readLocation(location.hash);
    tab = state.section;
    selected = state.course;
    hypothetical = false;
    if (
      selected &&
      data.courses.length &&
      !data.courses.some((c) => c.id === selected)
    )
      selected = null;
  }
  function writeLocation(hash: string) {
    if (location.hash !== hash) history.pushState(null, "", hash);
  }
  async function navigate(id: string, record = true) {
    if (record) writeLocation("#" + id);
    tab = id;
    selected = null;
    hypothetical = false;
    undoReset = null;
    closeMenu(false);
    notice = "";
    error = "";
    retryAction = null;
    window.scrollTo(0, 0);
    await tick();
    mainContent?.focus();
    if (remoteResources.includes(id) && !hasResource(id))
      await loadResource(id);
  }
  function hasResource(id: string) {
    if (recordResources.includes(id)) return !!recordPages[id];
    return id === "schedule" ? schedule.terms.length > 0 : !!resourceData[id];
  }
  async function loadHistorySubject(id: string): Promise<SubjectDetails> {
    const version = generation;
    return subjectCache.load(id, async () => {
      const response = await api({
        action: "read",
        resource: "history-subject",
        subject: id,
      });
      if (version !== generation || !authenticated)
        throw new Error("Your workspace changed. Open the subject again.");
      const details = response.data as SubjectDetails;
      return details;
    });
  }
  function loadResource(
    id: string,
    mode: "foreground" | "background" = "foreground",
  ): Promise<void> {
    const running = resourceLoads.get(id);
    if (running) {
      if (mode === "background") return running;
      const version = generation;
      busy = true;
      return running
        .then(() => {
          if (version !== generation || tab !== id) return;
          error = resourceFailures.get(id) ?? "";
          if (error) retryAction = () => loadResource(id);
        })
        .finally(() => {
          if (version === generation) busy = false;
        });
    }
    const task = fetchResource(id, mode).finally(() => {
      if (resourceLoads.get(id) === task) resourceLoads.delete(id);
    });
    resourceLoads.set(id, task);
    return task;
  }
  async function fetchResource(
    id: string,
    mode: "foreground" | "background",
  ): Promise<void> {
    const version = generation;
    const foreground = mode === "foreground";
    resourceFailures.delete(id);
    sectionFailures = { ...sectionFailures, [id]: "" };
    loadingSection = { ...loadingSection, [id]: true };
    if (foreground) {
      busy = true;
      error = "";
      retryAction = null;
    }
    try {
      const res = await api({ action: "read", resource: id }, !foreground);
      if (version !== generation || !authenticated) return;
      if (recordResources.includes(id)) {
        recordPages = { ...recordPages, [id]: readRecords(id, res.data) };
      } else if (id === "schedule") {
        const previous = schedule.currentTerm;
        const next = readSchedule(res.data);
        schedule = next.terms.some((term) => term.id === previous)
          ? { ...next, currentTerm: previous }
          : next;
      } else {
        resourceData = { ...resourceData, [id]: events(res.data, id) };
      }
      refreshTimes = { ...refreshTimes, [id]: Date.now() };
      if (id === "history") subjectCache.clear();
    } catch (e) {
      const message =
        e instanceof Error ? e.message : "Could not load this information.";
      if (version === generation) {
        resourceFailures.set(id, message);
        sectionFailures = { ...sectionFailures, [id]: message };
      }
      if (foreground && version === generation && tab === id) {
        error = message;
        errorTitle =
          (navigation.find((item) => item.id === id)?.label ?? "This section") +
          " could not be loaded";
        retryAction = () => loadResource(id);
      }
    } finally {
      loadingSection = { ...loadingSection, [id]: false };
      if (foreground && version === generation) busy = false;
    }
  }
  async function loadWorkspaceSections() {
    if (!authenticated) return;
    const version = generation;
    if (remoteResources.includes(tab) && !hasResource(tab))
      await loadResource(tab);
    if (version !== generation || !authenticated) return;
    // Keep searches comprehensive without fetching unvisited record pages.
    for (const id of searchableResources) {
      if (!hasResource(id)) void loadResource(id, "background");
    }
  }
  function openCourse(course: Course) {
    writeLocation(courseLocation(course.id));
    selected = course.id;
    tab = "grades";
    hypothetical = false;
    undoReset = null;
    closeMenu(false);
    window.scrollTo(0, 0);
    void tick().then(() => mainContent?.focus());
  }
  function removeAssignment(id: string) {
    if (!activeCourse) return;
    edits = {
      ...edits,
      [activeCourse.id]: {
        ...clone(activeCourse),
        assignments: activeCourse.assignments.filter(
          (a) => a.id !== id || !a.hypothetical,
        ),
      },
    };
  }
  const scoreKey = (assignmentId: string, field: "earned" | "possible") =>
    (activeCourse?.id ?? "") + ":" + assignmentId + ":" + field;
  // A score is a number the student typed. Anything else is held as a draft and
  // never reaches the estimate, so a stray keystroke cannot move the grade.
  function readScore(raw: string): { value: number | null; valid: boolean } {
    const text = raw.trim().replace(",", ".");
    if (!text) return { value: null, valid: true };
    const number = Number(text);
    return number >= 0 && Number.isFinite(number)
      ? { value: number, valid: true }
      : { value: null, valid: false };
  }
  function setDraft(key: string, value: string | null) {
    if (value !== null) {
      scoreDrafts = { ...scoreDrafts, [key]: value };
      return;
    }
    if (!(key in scoreDrafts)) return;
    const next = { ...scoreDrafts };
    delete next[key];
    scoreDrafts = next;
  }
  function editAssignment(
    id: string,
    key: "earned" | "possible" | "title" | "category",
    value: string,
  ) {
    if (!activeCourse) return;
    if (key === "title" || key === "category") {
      const course = clone(activeCourse);
      course.assignments = course.assignments.map((a) =>
        a.id === id ? { ...a, [key]: value } : a,
      );
      edits = { ...edits, [course.id]: course };
      return;
    }
    const draftKey = scoreKey(id, key);
    const read = readScore(value);
    if (!read.valid) {
      setDraft(draftKey, value);
      return;
    }
    const course = clone(activeCourse);
    course.assignments = course.assignments.map((a) => {
      if (a.id !== id) return a;
      if (key === "earned") return { ...a, earned: read.value };
      return read.value === null
        ? { ...a, possible: 0, emptyPossible: true }
        : { ...a, possible: read.value, emptyPossible: false };
    });
    edits = { ...edits, [course.id]: course };
    setDraft(draftKey, null);
  }
  function enableHypothetical() {
    hypothetical = !hypothetical;
    scoreDrafts = {};
    if (hypothetical && activeCourse && !edits[activeCourse.id])
      edits = { ...edits, [activeCourse.id]: clone(activeCourse) };
  }
  function addAssignment() {
    if (!activeCourse) return;
    const course = clone(activeCourse);
    course.assignments.unshift({
      id: crypto.randomUUID(),
      title: "Hypothetical assignment",
      category: course.categories[0]?.name ?? "Practice",
      earned: null,
      possible: 0,
      due: new Date().toISOString().slice(0, 10),
      hypothetical: true,
      emptyPossible: true,
    });
    edits = { ...edits, [course.id]: course };
  }
  function resetEdits() {
    if (!selected) return;
    const previous = edits[selected];
    const next = { ...edits };
    delete next[selected];
    edits = next;
    scoreDrafts = {};
    hypothetical = false;
    undoReset = previous ? { courseId: selected, course: previous } : null;
  }
  // A reset is one tap, so taking it back is one tap too.
  function restoreReset() {
    if (!undoReset) return;
    const { courseId, course } = undoReset;
    edits = { ...edits, [courseId]: course };
    undoReset = null;
    selected = courseId;
    hypothetical = true;
  }
  async function login(event: SubmitEvent) {
    event.preventDefault();
    loginError = "";
    loginBusy = true;
    try {
      const signedIn = await api({
        action: "login",
        username,
        password,
        remember: rememberSignIn,
      });
      cacheIdentity =
        typeof signedIn.cacheIdentity === "string"
          ? signedIn.cacheIdentity
          : null;
      password = "";
      showPassword = false;
      authenticated = true;
      data = { courses: [], terms: [], currentTerm: 0 };
      person = { name: "", school: "Your school", grade: "" };
      resourceData = {};
      recordPages = {};
      schedule = { terms: [], currentTerm: 0 };
      tab = "grades";
      writeLocation("#grades");
      await load();
      void loadWorkspaceSections();
    } catch (e) {
      loginError = e instanceof Error ? e.message : "Unable to sign in.";
    } finally {
      loginBusy = false;
    }
  }
  // A saved sign-in is renewed here, after the page has painted, instead of
  // during server rendering where a slow district would delay the response.
  async function restoreSavedSignIn() {
    if (restoring || authenticated) return;
    restoring = true;
    loginError = "";
    try {
      const answer = await requestPortal({ action: "session" });
      if (answer.connected !== true) {
        clearWorkspace();
        loginError =
          "Your saved sign-in has ended. Enter your username and password.";
        return;
      }
      cacheIdentity =
        typeof answer.cacheIdentity === "string" ? answer.cacheIdentity : null;
      loadCachedWorkspace();
      authenticated = true;
      await load();
      void loadWorkspaceSections();
    } catch (e) {
      loginError =
        e instanceof Error
          ? e.message
          : "Could not restore sign-in. Try again.";
    } finally {
      restoring = false;
      initialRestore = false;
    }
  }
  let downloading = $state<Record<string, boolean>>({});
  let downloadErrors = $state<Record<string, string>>({});
  const downloadKey = (id: string, messageId?: string) =>
    messageId ? "mail:" + messageId + ":" + id : id;
  async function downloadFile(
    item: Pick<EventItem, "id" | "filename">,
    messageId?: string,
  ) {
    if (!item.id || downloading[downloadKey(item.id, messageId)]) return;
    const id = item.id,
      key = downloadKey(item.id, messageId),
      version = generation;
    downloading = { ...downloading, [key]: true };
    downloadErrors = { ...downloadErrors, [key]: "" };
    try {
      const response = await fetch("/api/documents", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id,
          ...(messageId ? { kind: "mail", messageId } : {}),
        }),
        cache: "no-store",
      });
      if (!response.ok) {
        const answer = await response.json().catch(() => ({}));
        if (response.status === 401) {
          authenticated = false;
          clearWorkspace();
          loginError = answer.error || "Sign in again to download.";
        }
        throw new Error(answer.error || "Download failed. Try again.");
      }
      const blob = await response.blob();
      if (version !== generation || !authenticated) return;
      const disposition = response.headers.get("Content-Disposition") || "";
      const match = disposition.match(/filename\*=UTF-8''([^;]+)/i);
      const filename = match
        ? decodeURIComponent(match[1])
        : item.filename || "document";
      const link = document.createElement("a"),
        url = URL.createObjectURL(blob);
      link.href = url;
      link.download = filename;
      document.body.append(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
    } catch (e) {
      if (version === generation)
        downloadErrors = {
          ...downloadErrors,
          [key]: e instanceof Error ? e.message : "Download failed. Try again.",
        };
    } finally {
      if (version === generation)
        downloading = { ...downloading, [key]: false };
    }
  }
  function loadCachedWorkspace() {
    try {
      const name = readStudentName(localStorage, cacheIdentity);
      if (name) person = { ...person, name };
      const cached = readGradeCache(localStorage, cacheIdentity);
      if (cached) {
        data = cached.book;
        lastRefresh = cached.savedAt;
      }
    } catch {
      /* Normal network loading works without local storage. */
    }
  }
  function clearWorkspaceCache() {
    try {
      clearGradeCache(localStorage);
      clearStudentName(localStorage);
    } catch {
      /* Storage unavailable. */
    }
  }
  function clearWorkspace() {
    clearWorkspaceCache();
    cacheIdentity = null;
    downloading = {};
    downloadErrors = {};
    generation++;
    data = { courses: [], terms: [], currentTerm: 0 };
    person = { name: "", school: "Anoka-Hennepin", grade: "" };
    resourceData = {};
    recordPages = {};
    schedule = { terms: [], currentTerm: 0 };
    edits = {};
    scoreDrafts = {};
    inboxFilter = "";
    sectionFailures = {};
    loadingSection = {};
    searchOpen = false;
    searchQuery = "";
    undoReset = null;
    selected = null;
    password = "";
    lastRefresh = null;
    refreshTimes = {};
    retryAction = null;
    busy = false;
    resourceLoads.clear();
    resourceFailures.clear();
    subjectCache.clear();
  }
  async function logout() {
    let message = "";
    try {
      await api({ action: "logout" });
    } catch (e) {
      message =
        e instanceof Error ? e.message : "Could not fully sign out. Try again.";
    }
    // The server deletes cookies even when cleanup partially fails.
    authenticated = false;
    clearWorkspace();
    rememberSignIn = false;
    error = "";
    loginError = message;
  }
  async function changeTerm(value: string) {
    edits = {};
    scoreDrafts = {};
    undoReset = null;
    selected = null;
    hypothetical = false;
    writeLocation("#grades");
    await load(Number(value));
  }
  function changeScheduleTerm(value: string) {
    schedule = { ...schedule, currentTerm: Number(value) };
    notice = "";
  }
  function focusDialog(node: HTMLElement) {
    const previous = document.activeElement as HTMLElement | null;
    queueMicrotask(() =>
      node.querySelector<HTMLElement>("input,button")?.focus(),
    );
    const listener = (event: KeyboardEvent) => {
      if (event.key !== "Tab") return;
      const controls = [
        ...node.querySelectorAll<HTMLElement>(
          'button:not(:disabled),input,select,textarea,summary,a[href],[tabindex="0"]',
        ),
      ];
      const first = controls[0],
        last = controls.at(-1);
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last?.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first?.focus();
      }
    };
    node.addEventListener("keydown", listener);
    return {
      destroy() {
        node.removeEventListener("keydown", listener);
        previous?.focus();
      },
    };
  }
  function toggleTheme() {
    theme = dark ? "light" : "dark";
    document.documentElement.dataset.schoolityTheme = theme;
    try {
      localStorage.setItem("schoolity_theme", theme);
    } catch {
      // The theme still applies when browser storage is blocked.
    }
  }
  $effect(() => {
    if (
      !isMobile ||
      !mobileMenu ||
      !sidebar ||
      privacyOpen ||
      accountOpen ||
      searchOpen
    )
      return;
    const panel = sidebar;
    const before = document.activeElement as HTMLElement | null;
    const overflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    void tick().then(() =>
      sidebar?.querySelector<HTMLElement>("button,a")?.focus(),
    );
    const trap = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        e.preventDefault();
        closeMenu();
        return;
      }
      if (e.key !== "Tab") return;
      const list = [
        ...panel.querySelectorAll<HTMLElement>("button,a[href],input,select"),
      ].filter((n) => n.getBoundingClientRect().width > 0);
      if (!list.length) return;
      const first = list[0],
        last = list.at(-1);
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last?.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
    };
    document.addEventListener("keydown", trap);
    return () => {
      document.removeEventListener("keydown", trap);
      document.body.style.overflow = overflow;
      if (before?.isConnected) before.focus();
    };
  });
  onMount(() => {
    const motionQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
    const updateMotion = () => {
      reducedMotion = motionQuery.matches;
    };
    updateMotion();
    motionQuery.addEventListener("change", updateMotion);
    if (authenticated) loadCachedWorkspace();
    else if (!initialRestore) clearWorkspaceCache();
    const colorQuery = window.matchMedia("(prefers-color-scheme: dark)");
    const updateSystemTheme = () => {
      systemDark = colorQuery.matches;
      document.documentElement.dataset.schoolityTheme =
        theme ?? (systemDark ? "dark" : "light");
    };
    try {
      const storedTheme = localStorage.getItem("schoolity_theme");
      if (storedTheme === "light" || storedTheme === "dark") {
        theme = storedTheme;
      }
    } catch {
      // Follow the system theme when browser storage is blocked.
    }
    updateSystemTheme();
    colorQuery.addEventListener("change", updateSystemTheme);
    const mq = window.matchMedia("(max-width:760px)");
    const resize = () => {
      isMobile = mq.matches;
      if (!mq.matches) mobileMenu = false;
    };
    resize();
    mq.addEventListener("change", resize);
    applyLocation();
    const back = () => {
      applyLocation();
      closeMenu(false);
      if (remoteResources.includes(tab) && !hasResource(tab))
        void loadResource(tab);
    };
    window.addEventListener("popstate", back);
    const returned = (event: PageTransitionEvent) => {
      if (event.persisted && authenticated && !busy) void load();
    };
    window.addEventListener("pageshow", returned);
    if (authenticated) void load().then(loadWorkspaceSections);
    else if (initialRestore) void restoreSavedSignIn();
    return () => {
      motionQuery.removeEventListener("change", updateMotion);
      colorQuery.removeEventListener("change", updateSystemTheme);
      mq.removeEventListener("change", resize);
      window.removeEventListener("popstate", back);
      window.removeEventListener("pageshow", returned);
    };
  });
</script>

<svelte:head
  ><title>Schoolity · Student dashboard for Anoka-Hennepin</title><meta
    name="description"
    content="Sign in with your StudentVUE account to open your gradebook, schedule, attendance, and school records. Schoolity never changes what the district has on file."
  /><meta name="page-type" content="software" /><meta
    name="site-kind"
    content="software"
  /><meta
    property="og:title"
    content="Schoolity · Student dashboard for Anoka-Hennepin"
  /><meta
    property="og:description"
    content="Sign in with your StudentVUE account to open your gradebook, schedule, attendance, and school records."
  /><meta property="og:type" content="website" /><meta
    name="twitter:card"
    content="summary"
  /><link rel="icon" href="/favicon.svg" type="image/svg+xml" /></svelte:head
>
<svelte:window
  onkeydown={(e) => {
    if (e.key === "Escape") {
      privacyOpen = false;
      accountOpen = false;
      searchOpen = false;
      closeMenu();
    }
    if (
      e.key.toLowerCase() === "k" &&
      (e.metaKey || e.ctrlKey) &&
      authenticated &&
      !searchOpen &&
      !privacyOpen &&
      !accountOpen
    ) {
      e.preventDefault();
      openSearch();
    }
  }}
/>

<div
  class:signed-out={!authenticated && !openingWorkspace}
  class:workspace={authenticated || openingWorkspace}
  class="app-shell"
>
  {#if authenticated}
    <a class="skip-link" href="#workspace-main">Skip to school workspace</a>
    <aside
      id="school-navigation"
      bind:this={sidebar}
      class:mobile-open={mobileMenu}
      inert={(isMobile && !mobileMenu) ||
        privacyOpen ||
        accountOpen ||
        searchOpen}
      aria-hidden={isMobile && !mobileMenu}
    >
      <button
        class="mobile-nav-close icon-button"
        aria-label="Close navigation"
        onclick={() => closeMenu()}><Icon name="close" /></button
      >
      <a
        href="#grades"
        class="brand"
        onclick={(e) => {
          e.preventDefault();
          void navigate("grades");
        }}><span class="brand-symbol">S</span>Schoolity</a
      >
      <nav aria-label="Main navigation">
        {#each navGroups as group, index (index)}
          {#if group.label}
            <p class="nav-group-label">{group.label}</p>
          {/if}
          {#each group.items as item (item.id)}<button
              class:active={tab === item.id}
              aria-current={tab === item.id ? "page" : undefined}
              onclick={() => navigate(item.id)}
              ><span>{item.label}</span></button
            >{/each}
        {/each}
      </nav>

      <div class="sidebar-bottom">
        <button class="privacy-link" onclick={() => (privacyOpen = true)}
          >Privacy & connection</button
        >
        <button
          class="profile"
          aria-haspopup="dialog"
          onclick={() => (accountOpen = true)}
        >
          <span class="avatar" aria-hidden="true">
            {#if person.name}{person.name
                .split(" ")
                .map((s) => s[0])
                .slice(0, 2)
                .join("")}{:else}<Icon name="person" size={16} />{/if}
          </span>
          <span>
            {#if person.name}<strong>{person.name}</strong>
            {:else if profileLoading}<span
                class="skeleton profile-name-placeholder"
                aria-hidden="true"
              ></span>{/if}
            <small>Student account</small>
          </span>
        </button>
        <button class="sign-out-button" onclick={logout}>Sign out</button>
      </div>
    </aside>
    {#if isMobile && mobileMenu}<div
        class="navigation-backdrop"
        role="presentation"
        onclick={() => closeMenu()}
      ></div>{/if}
    <div
      class="main-shell"
      inert={(isMobile && mobileMenu) ||
        privacyOpen ||
        accountOpen ||
        searchOpen}
    >
      <div class="update-toast">
        {#if busy && tab === "grades"}
          <div
            class="update-status"
            role="status"
            aria-live="polite"
            aria-atomic="true"
            in:fly={{ y: -90, duration: reducedMotion ? 0 : 240 }}
            out:fly={{ y: -90, duration: reducedMotion ? 0 : 180 }}
          >
            <span class="update-spinner" aria-hidden="true"></span>
            <span
              >{data.courses.length
                ? "Updating your gradebook…"
                : "Loading your gradebook…"}</span
            >
          </div>
        {/if}
      </div>
      <header>
        <div class="breadcrumb">
          <button
            class="icon-button mobile-toggle"
            id="navigation-toggle"
            aria-label="Open navigation"
            aria-expanded={mobileMenu}
            aria-controls="school-navigation"
            onclick={() => (mobileMenu ? closeMenu() : (mobileMenu = true))}
            ><Icon name="menu" /></button
          ><strong>{navigation.find((n) => n.id === tab)?.label}</strong>
        </div>
        <div class="header-actions">
          <button
            class="icon-button"
            id="search-toggle"
            aria-label="Search your workspace"
            aria-keyshortcuts="Meta+K Control+K"
            aria-haspopup="dialog"
            onclick={openSearch}><Icon name="search" /></button
          >
          <button
            class="icon-button"
            aria-label="Toggle color theme"
            aria-pressed={dark}
            onclick={toggleTheme}><Icon name={dark ? "moon" : "sun"} /></button
          >
        </div>
      </header>
      <main
        id="workspace-main"
        bind:this={mainContent}
        tabindex="-1"
        aria-label="School workspace"
      >
        {#if error}<div class="alert" role="alert">
            <strong>{errorTitle}</strong>
            <p>{error}</p>
            <p>
              Check your connection. If it keeps failing, sign out and sign in
              again.
            </p>
            <div class="inline-actions">
              {#if retryAction}<button
                  class="primary small"
                  disabled={busy}
                  onclick={() => retryAction?.()}>Retry</button
                >{/if}<button class="text-button" onclick={() => (error = "")}
                >Dismiss</button
              >
            </div>
          </div>{/if}
        {#if undoReset}<div class="notice" role="status">
            Changes reset.
            <button class="text-button" onclick={restoreReset}>Undo</button>
          </div>{:else if notice}<div class="notice" role="status">
            {notice}
          </div>{/if}
        {#if activeCourse}
          <button class="back-link" onclick={() => navigate("grades")}
            >← All courses</button
          >
          <div class="page-heading course-heading">
            <div>
              <h1>{activeCourse.name}</h1>
              <p>
                {activeCourse.teacher} · Period {activeCourse.period} · Room {activeCourse.room}
              </p>
            </div>
          </div>
          <section class="course-progress" aria-label="Grade history">
            <div class="progress-heading">
              {#if startingCourse}<GradeSummary
                  course={activeCourse}
                  starting={startingCourse}
                  official={activeCourse.official}
                  scenario={hypothetical}
                />{/if}
              <details class="estimate-details">
                <summary>About estimates</summary>
                <p>
                  Schoolity estimates this course from the district's own
                  category totals when it sends them, and otherwise from the
                  graded assignments, weighted by the district's categories.
                  Work the district counts but does not list appears as a Hidden
                  Assignment at the top, and a hypothetical score moves only
                  this estimate. The school grade is reported by the district
                  and never changes here.
                </p>
              </details>
            </div>
            <div class="large-trend">
              <Trend
                values={trend(activeCourse, startingCourse)}
                dates={activeCourse.assignments
                  .filter(
                    (a) =>
                      a.earned !== null &&
                      !a.excluded &&
                      !a.hidden &&
                      !a.emptyPossible,
                  )
                  .toSorted((a, b) => Date.parse(a.due) - Date.parse(b.due))
                  .map((a) => a.due)}
                large
              />
            </div>
          </section>
          <div
            class="sr-only"
            role="status"
            aria-live="polite"
            aria-atomic="true"
          >
            {scenarioAnnouncement}
          </div>
          <section class="what-if">
            <div>
              <h2>Hypothetical</h2>
              <p>Local changes only.</p>
            </div>
            <button
              class:enabled={hypothetical}
              class="toggle-control"
              role="switch"
              aria-checked={hypothetical}
              aria-controls="assignment-table"
              onclick={enableHypothetical}><span></span>Edit scores</button
            >
          </section>
          <div class="section-heading">
            <h2>
              Assignments <span class="count"
                >{activeCourse.assignments.length}</span
              >
            </h2>
            {#if hypothetical}<div class="inline-actions">
                <button class="text-button" onclick={resetEdits}
                  >Reset changes</button
                ><button class="primary small" onclick={addAssignment}
                  >Add hypothetical</button
                >
              </div>{/if}
          </div>
          <div class="table-wrap" id="assignment-table">
            <table>
              <caption class="sr-only"
                >Assignments, scores, and grades for {activeCourse.name}.
                Hypothetical inputs only change your local scenario.</caption
              >
              <thead
                ><tr
                  ><th>Assignment</th><th>Category</th><th>Due</th><th>Score</th
                  ><th>Grade</th>{#if hypothetical}<th
                      ><span class="sr-only">Scenario actions</span></th
                    >{/if}</tr
                ></thead
              ><tbody
                >{#each activeCourse.assignments as a (a.id)}
                  {@const earnedKey = scoreKey(a.id, "earned")}
                  {@const possibleKey = scoreKey(a.id, "possible")}
                  {@const invalidEarned = scoreDrafts[earnedKey] !== undefined}
                  {@const invalidPossible =
                    scoreDrafts[possibleKey] !== undefined}
                  {@const earnedHint = `${a.id}-earned-hint`}
                  {@const possibleHint = `${a.id}-possible-hint`}<tr
                    class:hypothetical-row={a.hypothetical}
                    ><td data-label="Assignment"
                      >{#if hypothetical && !a.hidden}<input
                          aria-label={`Assignment title for ${a.title}`}
                          class="title-input"
                          value={a.title}
                          oninput={(e) =>
                            editAssignment(
                              a.id,
                              "title",
                              e.currentTarget.value,
                            )}
                        />{:else}<strong>{a.title}</strong
                        >{/if}{#if a.hypothetical}<span class="tiny-tag"
                          >Hypothetical</span
                        >{/if}{#if a.notCounted}<small>Not counted</small
                        >{:else if a.hidden}<small>Hidden</small
                        >{/if}{#if a.excluded}<small
                          >Excluded from calculation</small
                        >{/if}</td
                    ><td data-label="Category"
                      >{#if hypothetical && !a.hidden}<SelectMenu
                          label={`Category for ${a.title}`}
                          value={a.category}
                          options={categoryOptions.map((category) => ({
                            value: category,
                            label: category,
                          }))}
                          onchange={(value) =>
                            editAssignment(a.id, "category", value)}
                        />{:else}<span class="subtle-tag">{a.category}</span
                        >{/if}</td
                    ><td data-label="Due">{dateLabel(a.due)}</td><td
                      data-label="Score"
                      class:editing-score={hypothetical && !a.hidden}
                      >{#if hypothetical && !a.hidden}<div class="score-inputs">
                          <input
                            aria-label={`Points earned for ${a.title}`}
                            aria-invalid={invalidEarned}
                            aria-describedby={invalidEarned
                              ? earnedHint
                              : undefined}
                            type="text"
                            inputmode="decimal"
                            autocomplete="off"
                            value={scoreDrafts[earnedKey] ?? a.earned ?? ""}
                            placeholder="—"
                            oninput={(e) =>
                              editAssignment(
                                a.id,
                                "earned",
                                e.currentTarget.value,
                              )}
                          /><span>/</span><input
                            aria-label={`Points possible for ${a.title}`}
                            aria-invalid={invalidPossible}
                            aria-describedby={invalidPossible
                              ? possibleHint
                              : undefined}
                            type="text"
                            inputmode="decimal"
                            autocomplete="off"
                            value={scoreDrafts[possibleKey] ??
                              (a.emptyPossible ? "" : a.possible)}
                            oninput={(e) =>
                              editAssignment(
                                a.id,
                                "possible",
                                e.currentTarget.value,
                              )}
                          />
                        </div>
                        {#if invalidEarned}<small
                            class="score-hint"
                            id={earnedHint}>Earned: enter a number.</small
                          >{/if}
                        {#if invalidPossible}<small
                            class="score-hint"
                            id={possibleHint}>Possible: enter a number.</small
                          >{/if}{:else}{a.earned === null ? "—" : a.earned}
                        <span class="muted"
                          >/ {a.hidden && !a.notCounted ? 0 : a.possible}</span
                        >{/if}</td
                    ><td data-label="Grade"
                      >{#if a.notCounted}<span class="pending">Not counted</span
                        >{:else if a.hidden}<span class="pending">Hidden</span
                        >{:else if a.earned === null || a.emptyPossible}<span
                          class="pending">Not graded</span
                        >{:else if a.possible > 0}<span class="grade-label"
                          >{percentage((a.earned / a.possible) * 100)}</span
                        >{:else}Extra credit{/if}{#if a.earned !== null && !a.emptyPossible && a.possible > 0 && a.earned > a.possible}<small
                          class="score-hint">More points than possible.</small
                        >{/if}</td
                    >{#if hypothetical}<td
                        >{#if a.hypothetical}<button
                            class="remove-assignment icon-button"
                            aria-label={"Remove " + a.title}
                            onclick={() => removeAssignment(a.id)}
                            ><Icon name="close" size={16} /></button
                          >{/if}</td
                      >{/if}</tr
                  >{:else}<tr
                    ><td colspan={hypothetical ? 6 : 5}>No assignments yet.</td
                    ></tr
                  >{/each}</tbody
              >
            </table>
          </div>
        {:else if tab === "grades"}
          <div class="page-heading" id="grades">
            <div>
              <h1>Gradebook</h1>
            </div>
            <button
              class="refresh-button"
              disabled={busy}
              onclick={() => void load()}>Refresh</button
            >
          </div>
          <section class="stats-grid">
            <div class="stat-card">
              <span>Course average</span><strong>{percentage(average)}</strong>
            </div>
            <div class="stat-card">
              <span>Courses</span><strong>{data.courses.length}</strong>
            </div>
          </section>
          <div class="content-columns">
            <div class="courses-column">
              <div class="section-heading">
                <div>
                  <h2>
                    Your courses <span class="count">{data.courses.length}</span
                    >
                  </h2>
                  <p class="section-note">
                    Grades here are Schoolity estimates from the district's own
                    category totals when it sends them. Open a course for the
                    district's grade and how the estimate is worked out.
                  </p>
                </div>
              </div>
              <div class="term-line">
                <label for="reporting-period">Term</label><SelectMenu
                  id="reporting-period"
                  label="Reporting period"
                  value={String(data.currentTerm)}
                  options={data.terms.map((term) => ({
                    value: String(term.id),
                    label: term.name,
                  }))}
                  onchange={changeTerm}
                /><span>{refreshLabel}</span>
              </div>
              <div class="course-grid">
                {#each data.courses as course (course.id)}<button
                    class="course-card"
                    onclick={() => openCourse(course)}
                  >
                    <h3>{course.name}</h3>
                    <p>{course.teacher} <span>· Room {course.room}</span></p>
                    <div class="course-card-bottom">
                      <div>
                        <strong>{percentage(calculate(course))}</strong><span
                          class="letter-grade">{letter(calculate(course))}</span
                        >
                      </div>
                    </div></button
                  >{/each}
              </div>
              {#if busy && !data.courses.length}
                <div class="course-grid" aria-hidden="true">
                  {#each [0, 1, 2] as row (row)}
                    <div class="skeleton-card">
                      <div
                        class="skeleton"
                        style="width: 42%; height: 14px"
                      ></div>
                      <div
                        class="skeleton"
                        style="width: 66%; height: 11px; margin-top: 10px"
                      ></div>
                    </div>
                  {/each}
                </div>
              {/if}
              {#if !data.courses.length && !busy}<div class="empty-state">
                  <h3>No courses yet</h3>
                  <p>
                    No courses are available for this reporting period. Try
                    another period or refresh.
                  </p>
                </div>{/if}
            </div>
            <section
              class="recent-assignments"
              aria-labelledby="recent-assignments-title"
            >
              <h2 id="recent-assignments-title">Recent assignments</h2>
              <ul class="recent-assignment-list">
                {#each recentAssignments as assignment (assignment.id)}
                  <li>
                    <button
                      class="recent-assignment"
                      onclick={() => openCourse(assignment.course)}
                    >
                      <span class="recent-assignment-title"
                        >{assignment.title || "Untitled assignment"}</span
                      >
                      <span class="recent-assignment-course"
                        >{assignment.course.name}</span
                      >
                      <span class="recent-assignment-meta">
                        <span
                          >{assignment.due
                            ? dateLabel(assignment.due)
                            : "No due date"}</span
                        >
                        <span class="recent-assignment-score"
                          >{assignment.excluded
                            ? "Not for grading"
                            : assignment.notCounted
                              ? "Not counted"
                              : assignment.hidden
                                ? "Hidden"
                                : assignment.earned === null
                                  ? "Not graded"
                                  : `${assignment.earned} / ${assignment.possible}`}</span
                        >
                      </span>
                    </button>
                  </li>
                {:else}
                  <li class="recent-assignments-empty">
                    {busy
                      ? "Loading assignments…"
                      : "No assignments in this reporting period."}
                  </li>
                {/each}
              </ul>
            </section>
          </div>
        {:else if recordResources.includes(tab)}
          <div class="page-heading">
            <h1>{navigation.find((item) => item.id === tab)?.label}</h1>
            <button
              class="refresh-button"
              disabled={sectionBusy}
              aria-busy={sectionBusy}
              onclick={() => loadResource(tab)}>Refresh</button
            >
          </div>
          {#if refreshTimes[tab]}<p class="resource-freshness">
              Last updated {new Date(refreshTimes[tab]).toLocaleTimeString([], {
                hour: "numeric",
                minute: "2-digit",
              })}
            </p>{/if}
          {#if recordPages[tab]}
            {#key recordPages[tab]}<StudentRecords
                page={recordPages[tab]}
                loadSubject={loadHistorySubject}
              />{/key}
          {:else if sectionBusy}
            <div class="records-list" aria-hidden="true">
              {#each [0, 1] as row (row)}
                <div class="skeleton-card">
                  <div class="skeleton" style="width: 28%; height: 12px"></div>
                  <div
                    class="skeleton"
                    style="width: 58%; height: 12px; margin-top: 10px"
                  ></div>
                </div>
              {/each}
            </div>
          {:else if sectionFailures[tab] && !error}<div
              class="alert"
              role="alert"
            >
              <strong
                >{navigation.find((item) => item.id === tab)?.label} could not be
                loaded</strong
              >
              <p>{sectionFailures[tab]}</p>
              <p>
                Check your connection. If it keeps failing, sign out and sign in
                again.
              </p>
              <div class="inline-actions">
                <button class="primary small" onclick={() => loadResource(tab)}
                  >Retry</button
                >
              </div>
            </div>
          {:else if !error}<p class="records-empty">
              No information has been loaded.
              <button class="text-button" onclick={() => loadResource(tab)}
                >Load {navigation.find((item) => item.id === tab)
                  ?.label}</button
              >
            </p>{/if}
        {:else}
          <div class="page-heading">
            <div>
              <h1>
                {tab === "schedule"
                  ? "Schedule"
                  : tab === "mail"
                    ? "Inbox"
                    : "Documents"}
              </h1>
            </div>
            <button
              class="refresh-button"
              disabled={sectionBusy}
              aria-busy={sectionBusy}
              onclick={() => loadResource(tab)}>Refresh</button
            >
          </div>
          {#if tab === "schedule" && schedule.terms.length}
            <div class="term-line">
              <SelectMenu
                label="Schedule term"
                value={String(schedule.currentTerm)}
                options={schedule.terms.map((term) => ({
                  value: String(term.id),
                  label: term.name,
                }))}
                onchange={changeScheduleTerm}
              /><span>{selectedScheduleTerm?.classes.length ?? 0} classes</span>
            </div>
          {/if}
          {#if refreshTimes[tab]}<p class="resource-freshness">
              Last updated {new Date(refreshTimes[tab]).toLocaleTimeString([], {
                hour: "numeric",
                minute: "2-digit",
              })}
            </p>{/if}
          {#if tab === "mail" && (resourceData.mail?.length ?? 0) > 0}
            <div class="filter-row">
              <label for="inbox-filter">Filter</label>
              <input
                id="inbox-filter"
                type="search"
                placeholder="Subject, sender or date"
                autocomplete="off"
                bind:value={inboxFilter}
              />
              <span
                >{mailResults.length} of {resourceData.mail?.length ?? 0}</span
              >
              {#if inboxFilter}<button
                  class="text-button"
                  onclick={() => (inboxFilter = "")}>Clear</button
                >{/if}
            </div>
          {/if}
          {#if sectionBusy && !shownRecords.length}
            <div class="records-list" aria-hidden="true">
              {#each [0, 1, 2] as row (row)}
                <div class="skeleton-card">
                  <div class="skeleton" style="width: 34%; height: 13px"></div>
                  <div
                    class="skeleton"
                    style="width: 62%; height: 11px; margin-top: 10px"
                  ></div>
                </div>
              {/each}
            </div>
          {/if}
          {#if sectionFailures[tab] && !error}
            <div class="alert" role="alert">
              <strong
                >{navigation.find((item) => item.id === tab)?.label} could not be
                loaded</strong
              >
              <p>{sectionFailures[tab]}</p>
              <p>
                Check your connection. If it keeps failing, sign out and sign in
                again.
              </p>
              <div class="inline-actions">
                <button class="primary small" onclick={() => loadResource(tab)}
                  >Retry</button
                >
              </div>
            </div>
          {/if}
          <section class="records-list">
            {#each tab === "mail" ? mailResults : shownRecords as item, index (item.id ?? index)}{#if tab === "mail"}{#key item}<details
                    class="mail-message"
                  >
                    <summary
                      ><span class="mail-heading"
                        ><span>{item.title || "Untitled message"}</span><span
                          class="mail-author"
                          >{item.author || "Unknown sender"}</span
                        ></span
                      ><Icon name="chevron" size={16} /></summary
                    >
                    <div class="mail-content">
                      <small>{item.date}</small>
                      <p>
                        {#if item.bodyParts}{#each item.bodyParts as part}{#if part.href}<a
                                href={part.href}
                                target="_blank"
                                rel="noopener noreferrer">{part.text}</a
                              >{:else}{part.text}{/if}{/each}{:else}{item.detail ||
                            "No message content."}{/if}
                      </p>
                      {#if item.attachments?.length}<section
                          class="mail-attachments"
                          aria-label="Message attachments"
                        >
                          <h3>Attachments</h3>
                          <ul>
                            {#each item.attachments as attachment (attachment.id)}<li
                              >
                                <span class="attachment-name"
                                  >{attachment.filename}</span
                                ><button
                                  class="primary small"
                                  aria-label={"Download " + attachment.filename}
                                  disabled={!item.id ||
                                    !attachment.id ||
                                    downloading[
                                      downloadKey(attachment.id, item.id)
                                    ]}
                                  onclick={() =>
                                    downloadFile(attachment, item.id)}
                                  >{downloading[
                                    downloadKey(attachment.id, item.id)
                                  ]
                                    ? "Downloading…"
                                    : !item.id || !attachment.id
                                      ? "Unavailable"
                                      : "Download"}</button
                                >
                                {#if downloadErrors[downloadKey(attachment.id, item.id)]}<p
                                    class="document-error"
                                    role="alert"
                                  >
                                    {downloadErrors[
                                      downloadKey(attachment.id, item.id)
                                    ]}
                                  </p>{/if}
                              </li>{/each}
                          </ul>
                        </section>{/if}
                    </div>
                  </details>{/key}{:else if tab === "documents"}<button
                  class="record-card document-card"
                  disabled={!item.id || downloading[item.id]}
                  aria-label={"Download " + item.title}
                  aria-busy={!!item.id && !!downloading[item.id]}
                  onclick={() => downloadFile(item)}
                >
                  <span class="document-copy"
                    ><small>{item.date}</small><strong>{item.title}</strong
                    ><span>{item.detail}</span></span
                  >
                  {#if !item.id || downloading[item.id]}<span
                      class="document-status"
                      role="status"
                      >{item.id ? "Downloading…" : "Unavailable"}</span
                    >{/if}
                </button>{#if item.id && downloadErrors[item.id]}<p
                    class="document-error"
                    role="alert"
                  >
                    {downloadErrors[item.id]}
                  </p>{/if}{:else}<article class="record-card">
                  <div>
                    <small>{item.date}</small>
                    <h3>{item.title}</h3>
                    <p>{item.detail}</p>
                  </div>
                </article>{/if}{/each}{#if tab === "mail" && inboxFilter.trim() && !mailResults.length}<div
                class="empty-state"
              >
                <h2>No messages match</h2>
                <p>
                  Clear the filter to see all {resourceData.mail?.length ?? 0}
                  messages.
                </p>
              </div>{:else if !shownRecords.length && !sectionBusy && !sectionFailures[tab]}<div
                class="empty-state"
              >
                {#if tab === "schedule"}
                  <h2>No classes to show</h2>
                  <p>
                    {schedule.terms.length
                      ? "No classes were returned for this term. Try another term or refresh."
                      : "No schedule was returned. Try refreshing."}
                  </p>
                {:else}
                  <h2>No records to show</h2>
                  <p>
                    No records returned, or this district format isn’t supported
                    yet.
                  </p>
                {/if}
              </div>{/if}
          </section>
          {#if tab === "mail"}<p class="calculation-note">
              Latest 50 messages.
            </p>{/if}
        {/if}
      </main>
    </div>
  {/if}
  {#if openingWorkspace}
    <main class="workspace-opening">
      <p role="status">Opening Schoolity…</p>
    </main>
  {:else if !authenticated}
    <main class="login-page" inert={privacyOpen} data-enter>
      <a class="skip-link" href="#login-form">Skip to sign-in form</a>
      <div class="login-shell">
        <div class="login-primary">
          <div class="login-topbar">
            <div class="login-brand" aria-label="Schoolity">
              <span class="login-mark" aria-hidden="true">S</span><span
                class="login-wordmark">Schoolity</span
              >
            </div>
            <button class="login-privacy" onclick={() => (privacyOpen = true)}
              >Privacy</button
            >
          </div>

          <div class="login-hero">
            <h1 id="login-title" data-rise style="--i: 1">
              The Anoka-Hennepin student dashboard.
            </h1>
            <p class="login-deck" data-rise style="--i: 2">
              Your gradebook, schedule, attendance, and records.
            </p>

            <section
              class="login-form-panel"
              id="login-form"
              aria-labelledby="signin-title"
              tabindex="-1"
              data-rise
              style="--i: 3"
            >
              <h2 class="login-form-title" id="signin-title">Sign in</h2>
              <form onsubmit={login}>
                <label class="field" for="school-username">
                  <span>Username</span>
                  <input
                    id="school-username"
                    required
                    bind:value={username}
                    autocomplete="username"
                    spellcheck="false"
                  />
                </label>
                <div class="field">
                  <label for="school-password">Password</label>
                  <div class="password-control">
                    <input
                      id="school-password"
                      required
                      type={showPassword ? "text" : "password"}
                      bind:value={password}
                      autocomplete="current-password"
                    /><button
                      class="password-reveal"
                      type="button"
                      aria-controls="school-password"
                      aria-pressed={showPassword}
                      onclick={() => (showPassword = !showPassword)}
                      >{showPassword ? "Hide" : "Show"}<span class="sr-only">
                        password</span
                      ></button
                    >
                  </div>
                </div>
                <div class="remember-block">
                  <label class="remember-sign-in">
                    <input
                      type="checkbox"
                      bind:checked={rememberSignIn}
                      aria-describedby="remember-hint"
                    />
                    <span>Keep me signed in for 30 days</span>
                  </label>
                  <p class="remember-hint" id="remember-hint">
                    Stores an encrypted copy of your school login on Schoolity's
                    server. Signing out removes it.
                  </p>
                </div>
                {#if loginError}<div class="form-error" role="alert">
                    {loginError}
                  </div>{/if}
                <button
                  class="primary login-submit"
                  type="submit"
                  disabled={loginBusy}
                  ><span>{loginBusy ? "Signing in…" : "Sign in"}</span></button
                >
              </form>
              <p class="login-help">
                Use the same username and password as the district portal.
                Trouble signing in?
                <a
                  href="https://synergyportal.anoka.k12.mn.us"
                  target="_blank"
                  rel="noopener noreferrer">Open StudentVUE</a
                >
              </p>
              {#if sessionData.retrySavedSignIn}<button
                  class="login-text-button"
                  onclick={restoreSavedSignIn}>Retry saved sign-in</button
                >{/if}
            </section>
          </div>
        </div>

        <aside class="login-index" aria-labelledby="index-title">
          <div class="index-head" data-rise style="--i: 2">
            <h2 id="index-title">Inside the workspace</h2>
          </div>
          <ul class="index-list" data-rise style="--i: 3">
            {#each indexRows as row (row.name)}
              <li>
                <span class="index-copy">
                  <span class="index-name">{row.name}</span>
                  <span class="index-detail">{row.detail}</span>
                </span>
              </li>
            {/each}
          </ul>
          <div class="index-note" data-rise style="--i: 4">
            <p class="index-note-title">District records stay unchanged.</p>
            <p>
              Grade estimates use assignments; district-reported grades stay
              separate.
            </p>
          </div>
        </aside>
      </div>
      <footer class="login-footer">
        <p>
          Independent student project. Not affiliated with or endorsed by
          Anoka-Hennepin Schools or Edupoint.
        </p>
        <p class="login-credit">
          Inter &amp; Inter Tight · SIL Open Font License
        </p>
      </footer>
    </main>
  {/if}
  {#if privacyOpen}<div
      class="modal-backdrop"
      role="presentation"
      onclick={(e) => {
        if (e.target === e.currentTarget) privacyOpen = false;
      }}
    >
      <div
        use:focusDialog
        class="modal privacy-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="privacy-title"
        tabindex="-1"
      >
        <button
          class="modal-close icon-button"
          aria-label="Close privacy"
          onclick={() => (privacyOpen = false)}><Icon name="close" /></button
        >
        <h2 id="privacy-title">Privacy</h2>
        <p class="privacy-summary">
          Saved sign-in keeps an encrypted copy of your school login on
          Schoolity's server for up to 30 days. Signing out removes it.
        </p>
        <p>Schoolity is independent of your district and Edupoint.</p>
        <details class="privacy-details">
          <summary>Connection details</summary>
          <h3>When you connect</h3>
          <p>
            Your username and password pass through this app's server to sign in
            to your district. Schoolity holds the resulting access token in
            memory locally or in a shared store on Vercel until the district
            session expires (up to 30 days). Your browser receives an HTTP-only
            session cookie. If you choose “Keep me signed in”, the server stores
            your username and password encrypted for up to 30 days so an expired
            school session can renew automatically. A separate HTTP-only cookie
            identifies that saved sign-in. Your password is never stored in
            browser storage. Signing out deletes the saved login and ends every
            session linked to it.
          </p>
          <h3>Where your information lives</h3>
          <p>
            Your name and last gradebook are saved in this browser for up to
            seven days and shown after sign-in while fresh information loads.
            Signing out clears them. Other school records remain in page memory.
            API responses are marked no-store. Your color theme is also saved
            locally. Hosting and session-store operators can access data passing
            through its server, including decrypting saved sign-ins if they
            control the encryption key.
          </p>
          <h3>Grade estimates</h3>
          <p>
            Some district features are still being verified. Grade estimates may
            differ from district rules.
          </p>
        </details>
        <button class="primary" onclick={() => (privacyOpen = false)}
          >Done</button
        >
      </div>
    </div>{/if}
  {#if searchOpen}<div
      class="modal-backdrop"
      role="presentation"
      onclick={(e) => {
        if (e.target === e.currentTarget) closeSearch();
      }}
    >
      <div
        use:focusDialog
        class="modal search-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="search-title"
        tabindex="-1"
      >
        <h2 id="search-title">Search</h2>
        <input
          type="search"
          bind:value={searchQuery}
          aria-label="Search courses, assignments, messages, documents and classes"
          placeholder="Course, assignment, message or document"
          autocomplete="off"
          onkeydown={(e) => {
            if (e.key === "Enter" && searchResults.length) {
              e.preventDefault();
              void openSearchResult(searchResults[0]);
            }
          }}
        />
        {#if searchQuery.trim()}
          {#if searchResults.length}<p class="search-count" role="status">
              {searchMatches.length > searchResults.length
                ? `${searchResults.length} of ${searchMatches.length} results`
                : searchMatches.length === 1
                  ? "1 result"
                  : `${searchMatches.length} results`}
            </p>
            <ul class="search-results">
              {#each searchResults as result (result.id)}<li>
                  <button onclick={() => void openSearchResult(result)}>
                    <span>{result.title}</span>
                    <small>{result.kind} · {result.detail}</small>
                  </button>
                </li>{/each}
            </ul>
          {:else}<p class="search-empty" role="status">
              No matches in your workspace.
            </p>{/if}
        {:else}<p class="search-empty">
            Search the courses, assignments, messages, documents and classes
            already loaded.
          </p>{/if}
        <button class="primary" onclick={() => closeSearch()}>Done</button>
      </div>
    </div>{/if}
  {#if accountOpen}<div
      class="modal-backdrop"
      role="presentation"
      onclick={(e) => {
        if (e.target === e.currentTarget) accountOpen = false;
      }}
    >
      <div
        use:focusDialog
        class="modal account-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="account-title"
        tabindex="-1"
      >
        <button
          class="modal-close icon-button"
          aria-label="Close account"
          onclick={() => (accountOpen = false)}><Icon name="close" /></button
        >
        <h2 id="account-title">Account</h2>
        <dl class="account-fields">
          <div>
            <dt>Name</dt>
            <dd>{person.name || "Unavailable"}</dd>
          </div>
          <div>
            <dt>School</dt>
            <dd>{person.school}</dd>
          </div>
          {#if person.grade}<div>
              <dt>Grade</dt>
              <dd>{person.grade}</dd>
            </div>{/if}
          <div>
            <dt>Student ID</dt>
            <dd>{person.studentId ?? "Not provided"}</dd>
          </div>
        </dl>
        <p class="account-note">
          District-provided information. Schoolity does not change it.
        </p>
        <button class="primary" onclick={() => (accountOpen = false)}
          >Done</button
        >
      </div>
    </div>{/if}
</div>
