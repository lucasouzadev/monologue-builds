import { readFileSync } from "node:fs";

const log = readFileSync(process.argv[2], "utf8");
const phase = [...log.matchAll(/^BDA_PHASE (baseline|candidate) (EV-(?:01|02|04|09))\s*$/gm)].at(-1);
const failures = new Set([...log.matchAll(/BottomDockUITests\.swift:(\d{1,4})(?::\d{1,4})?:\s+(?:error|failed)\b/g)].map(match => match[1]));

if (phase) console.log(`Último cenário iniciado: ${phase[1]} ${phase[2]}.`);
for (const line of failures) console.log(`Falha em BottomDockUITests.swift, linha ${line}.`);
if (!phase && !failures.size) console.log("XCUITest falhou sem marcador de cenário ou linha identificável.");
