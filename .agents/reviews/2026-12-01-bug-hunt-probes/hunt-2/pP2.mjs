import { Temporal } from '/private/tmp/claude-501/-Users-pbtz-src-github-com-pedrobtz-zutempo/f1f2217e-667e-4755-acc3-210338471e72/scratchpad/hunt/oracle/node_modules/temporal-polyfill/index.js';
const a = Temporal.ZonedDateTime.from('2026-01-01T00:00[UTC]');
for (const z of ['Etc/UTC', 'Etc/GMT', 'GMT', 'Greenwich', 'Etc/GMT+0']) console.log(z, String(a.until(Temporal.ZonedDateTime.from('2026-03-01T00:00[' + z + ']'), { largestUnit: 'day' })));
