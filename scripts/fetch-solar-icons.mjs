#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';

const outDir = path.resolve(process.cwd(), 'Sources/PureMac/Resources/SolarIcons');
fs.mkdirSync(outDir, { recursive: true });

// Official Solar Icons names (https://solar-icons.dev/vi) via Iconify Solar catalog
const icons = [
  // Bold Duotone — primary navigation, hero cards, categories, status
  'stars-minimalistic-bold-duotone',
  'bolt-circle-bold-duotone',
  'trash-bin-minimalistic-bold-duotone',
  'pie-chart-2-bold-duotone',
  'box-minimalistic-bold-duotone',
  'chart-2-bold-duotone',
  'settings-bold-duotone',
  'shield-check-bold-duotone',
  'cpu-bolt-bold-duotone',
  'server-square-bold-duotone',
  'code-square-bold-duotone',
  'smartphone-2-bold-duotone',
  'layers-minimalistic-bold-duotone',
  'rocket-2-bold-duotone',
  'broom-bold-duotone',
  'folder-with-files-bold-duotone',
  'check-circle-bold-duotone',
  'danger-triangle-bold-duotone',
  'lock-keyhole-bold-duotone',
  'battery-charge-minimalistic-bold-duotone',
  'flame-bold-duotone',
  'wi-fi-router-bold-duotone',
  'ssd-round-bold-duotone',
  'widget-5-bold-duotone',
  // Linear — inline actions, toolbar, search, controls
  'magnifer-linear',
  'refresh-linear',
  'folder-open-linear',
  'trash-bin-trash-linear',
  'close-circle-linear',
  'play-linear',
  'stop-linear',
  'tuning-2-linear',
  'info-circle-linear',
  'arrow-right-up-linear',
  'alt-arrow-right-linear',
  'restart-linear',
  'add-folder-linear',
  'globe-linear',
  'power-linear'
];

// Fallback mapping if a specific icon name differs slightly in Iconify Solar
const fallbacks = {
  'broom-bold-duotone': 'magic-stick-3-bold-duotone',
  'magnifer-linear': 'minimalistic-magnifer-linear'
};

async function fetchIcon(name) {
  const tryNames = [name, ...(fallbacks[name] ? [fallbacks[name]] : [])];
  for (const candidate of tryNames) {
    const url = `https://api.iconify.design/solar/${candidate}.svg?width=64&height=64`;
    const res = await fetch(url);
    if (res.ok) {
      const svg = await res.text();
      if (svg.includes('<svg') && svg.includes('</svg>')) {
        fs.writeFileSync(path.join(outDir, `${name}.svg`), svg, 'utf8');
        return { name, ok: true, used: candidate };
      }
    }
  }
  return { name, ok: false };
}

const results = await Promise.all(icons.map(fetchIcon));
const failed = results.filter(r => !r.ok);
console.log(`Fetched ${results.length - failed.length}/${results.length} Solar Icons SVGs into ${outDir}`);
if (failed.length > 0) {
  console.error('Failed icons:', failed.map(f => f.name));
  process.exit(1);
}
