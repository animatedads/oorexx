/* labels.rex -- (v0.6.1) the labels of two edges out of one decision do not run into each
   other, or into the segment they belong to.  A stand-in window records what is written.
   Run it as tests/model.rex is run.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  24 Dec 2026.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
bad = 0
do pair over .array~of("yes no", "condition true", "customer_is_known otherwise")
  parse var pair a b
  g = .OodFlowMermaid~read(.array~of("flowchart TD", "  S([Start]) --> V{Known?}", "  V -->|" || a || "| P[Price]", "  V -->|" || b || "| F[Reject]"))
  view = .OodFlowView~new(g)
  view~relayout(.OodFlowMeasure~new)
  win = .StandInWindow~new
  view~fit(500, 400)
  view~paint(win, 1, 500, 400)
  parse value win~texts[a] with ax ay
  parse value win~texts[b] with bx by
  clear = ax + win~wide(a) <= bx | bx + win~wide(b) <= ax | abs(ay - by) >= 14
  say word("FAIL PASS", clear + 1) "labels apart:" a "at" ax ay", wide" win~wide(a)";" b "at" bx by", wide" win~wide(b)
  if \clear then bad += 1
  inside = min(ax, bx) >= 0 & max(ax + win~wide(a), bx + win~wide(b)) <= 500
  say word("FAIL PASS", inside + 1) "labels inside the window after fit"
  if \inside then bad += 1
end
say (6 - bad) "of 6 checks pass"
exit bad
::requires "OodFlowView.cls"
::requires "OodFlowMermaid.cls"
::class StandInWindow
::attribute texts get
::method init
  expose texts
  texts = .directory~new
::method wide
  use strict arg t
  return 7 * t~length
::method getTextExtent
  use strict arg dc, t
  return .directory~of(.array~of("WIDTH", self~wide(t)), .array~of("HEIGHT", 14))
::method writeDirect
  expose texts
  use arg dc, x, y, t
  texts[t] = x y
  return 0
::method unknown
  return 1
