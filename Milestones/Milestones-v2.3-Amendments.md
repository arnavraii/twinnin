# Design Milestones v2.3 — Amendment C5 (M7 exit gate)

## Amendment C (continued) - M7 exit gate (v2.3)

> Approved as CR-018 at the M5 architecture gate, 2026-10-15. It amends the M7 exit gate only. No other milestone definition changes.

### C5. M7 exit requires implemented production renderer treatment

M7 - Game Engine does not exit merely because five renderers function end to end. All five MVP renderers must carry their approved production visual and material treatment, implemented, and must pass the renderer-distinction requirements recorded at M4.

- The revised M7 exit gate reads: two-user game end-to-end passes for all five renderers, AND all five renderers carry implemented approved production visual and material treatment, AND the four-axis distinction requirement passes per renderer - composition, gesture, material and reveal path - under the monochrome, text-removed test.
- Placeholder or geometric art does not satisfy the gate. A renderer that functions but is unfinished leaves the deficiency to be discovered at M11, where it is most expensive.
- Production art for the four renderers other than Chemistry Cards is a parallel workstream that must complete before M7 closes. Its effort is not inferred from Chemistry Cards; card stock was the most tractable of the five materials.
This amendment lengthens M7 rather than adding scope: the production treatment was already required by the approved M2 and M4 baselines. The amendment makes the M7 gate capable of detecting its absence.

