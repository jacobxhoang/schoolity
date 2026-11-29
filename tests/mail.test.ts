import { test } from "node:test";
import assert from "node:assert/strict";
import { events } from "../src/lib/portal-data.ts";
test("mail keeps senders separate from the title and message body", () => {
  const [message] = events(
    {
      inboxItemListings: [
        {
          subject: "Class update",
          from: [{ details1: "Teacher One" }, { details1: "Teacher Two" }],
          messageText: "<p>Bring your notebook &amp; pencil.</p>",
        },
      ],
    },
    "mail",
  );
  assert.equal(message.title, "Class update");
  assert.equal(message.author, "Teacher One, Teacher Two");
  assert.equal(message.detail.trim(), "Bring your notebook & pencil.");
});
test("missing sender data leaves the title and body usable", () => {
  const [message] = events(
    { inboxItemListings: [{ subject: "Notice", messageText: "Message body" }] },
    "mail",
  );
  assert.equal(message.author, "");
  assert.equal(message.detail, "Message body");
  assert.equal(message.title, "Notice");
});

test("mail preserves repeated link labels, nested formatting and visible URLs in order", () => {
  const messageText =
    '<p><a href="https://example.org/a?x=1&amp;y=2"><b>Here</b></a> or <a href="https://example.org/b">Here</a>. Visit https://example.org/c.</p><script>hidden()</script><a href="javascript:alert(1)">Other</a>';
  const [message] = events({ inboxItemListings: [{ messageText }] }, "mail");
  assert.equal(
    message.detail,
    "Here or Here. Visit https://example.org/c.\nOther",
  );
  assert.deepEqual(
    message.bodyParts?.filter((part) => part.href),
    [
      { text: "Here", href: "https://example.org/a?x=1&y=2" },
      { text: "Here", href: "https://example.org/b" },
      { text: "https://example.org/c", href: "https://example.org/c" },
    ],
  );
});
test("escaped message anchors retain the destination", () => {
  const [message] = events(
    {
      inboxItemListings: [
        {
          messageText:
            "&lt;a href=&quot;https://example.org/form&quot;&gt;Vote&lt;/a&gt;",
        },
      ],
    },
    "mail",
  );
  assert.deepEqual(message.bodyParts, [
    { text: "Vote", href: "https://example.org/form" },
  ]);
});
