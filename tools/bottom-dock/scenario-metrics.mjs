import { readFile } from "node:fs/promises";
import { resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [sourceParser, evidenceDir] = process.argv.slice(2);
const { parseDockCapture } = await import(pathToFileURL(resolve(sourceParser)));
const runnerLog = await readFile(resolve(evidenceDir, "xcuitest.log"), "utf8");
const number = (value) => Number.isFinite(value) ? value : null;

function keyboardStates(frames) {
  const states = [];
  for (const frame of frames) {
    const state = frame.keyboardProgress <= 0.01 ? "closed" : frame.keyboardProgress >= 0.99 ? "open" : null;
    if (state && state !== states.at(-1)) states.push(state);
  }
  return states;
}

async function measure(mode) {
  async function read(epoch) {
    return parseDockCapture(await readFile(resolve(evidenceDir, `bottom-dock-${mode}-${epoch}.log`), "utf8"), mode);
  }
  const [tagFrames, cycleFrames, tabFrames] = await Promise.all([read(2), read(3), read(4)]);
  const panelFrames = tagFrames.filter(frame => frame.panel && frame.keyboardProgress >= 0.99);
  const minimumReadingHeightPt = panelFrames.length
    ? number(Math.min(...panelFrames.map(frame => Math.max(0, frame.readingBoundary - frame.header.y - frame.header.height))))
    : null;
  const states = keyboardStates(cycleFrames);
  const tabs = tabFrames.map(frame => frame.tab).filter((tab, index, all) => index === 0 || tab !== all[index - 1]);
  const expectedTabs = [0, ...Array.from({ length: 5 }, () => [1, 2, 3, 0]).flat()];
  const rise = runnerLog.match(new RegExp(`BDA_EDITOR_RISE ${mode} (-?\\d+(?:\\.\\d+)?)\\b`))?.[1];
  return {
    ev01: { accessibilityEditorRisePt: rise === undefined ? null : number(Number(rise)) },
    ev02: {
      panelFramesWithKeyboard: panelFrames.length,
      focusedSearchFramesWithKeyboard: panelFrames.filter(frame => frame.focus === "tagSearch").length,
      minimumReadingHeightPt,
      panelDismissed: tagFrames.at(-1).panel === null,
    },
    ev04: {
      completedCycles: states.filter((state, index) => state === "closed" && states[index - 1] === "open").length,
      finalKeyboardClosed: states.at(-1) === "closed",
      restAnchorDriftPt: Number.isFinite(cycleFrames[0].anchorDistance) && Number.isFinite(cycleFrames.at(-1).anchorDistance)
        ? number(cycleFrames.at(-1).anchorDistance - cycleFrames[0].anchorDistance) : null,
      restOffsetDriftPt: number(cycleFrames.at(-1).offset - cycleFrames[0].offset),
    },
    ev09: {
      observedTransitions: tabs.length - 1,
      matchedExpectedOrder: tabs.length === expectedTabs.length && tabs.every((tab, index) => tab === expectedTabs[index]),
      returnedToToday: tabs.at(-1) === 0,
    },
  };
}

const [baseline, candidate] = await Promise.all([measure("baseline"), measure("candidate")]);
console.log(JSON.stringify({ baseline, candidate }, null, 2));
