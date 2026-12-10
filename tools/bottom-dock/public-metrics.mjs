import { readFileSync, writeFileSync } from "node:fs";

const [input, output] = process.argv.slice(2);
const report = JSON.parse(readFileSync(input, "utf8"));
if (report.scenario !== "EV-01") throw new Error("Expected EV-01 metrics");
const number = (value) => Number.isFinite(value) ? value : null;
function metrics(mode) {
  const data = report[mode];
  if (!data || !Number.isInteger(data.frames) || data.frames < 2 || data.frames > 1200) {
    throw new Error("Invalid frame count");
  }
  const rise = data.firstProjectedDivergence;
  return {
    frames: data.frames,
    anchoredStart: data.anchoredStart === true,
    opened: data.opened === true,
    measuredDockAvailable: data.measuredDockAvailable === true,
    finalInsetErrorPt: number(data.finalInsetErrorPt),
    firstProjectedDivergence: rise ? {
      msFromStart: number(rise.msFromStart),
      anchorErrorPt: number(rise.anchorErrorPt),
      projectedDockRisePt: number(rise.projectedDockRisePt),
      measuredDockRisePt: number(rise.measuredDockRisePt),
    } : null,
  };
}
writeFileSync(output, JSON.stringify({ scenario: "EV-01", baseline: metrics("baseline"), candidate: metrics("candidate") }, null, 2) + "\n");
