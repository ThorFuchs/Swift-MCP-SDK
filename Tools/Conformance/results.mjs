// SPDX-License-Identifier: Apache-2.0
// Interpret referee evidence only; this does not select or run scenarios.
export function matchesScenario(relative, leg, scenario) {
  const prefix = leg === 'server' ? `server-${scenario}-` : `${scenario}-`;
  return relative.startsWith(prefix) && /^\d{4}-\d\d-\d\dT/.test(relative.slice(prefix.length));
}
export function classifyChecks(checks, commandPassed = true) {
  if (!Array.isArray(checks) || checks.length === 0) return {status:'HARNESS_ERROR'};
  const statuses = checks.map(c => c.status);
  const harness = checks.some(c => String(c.id).includes('wire-schema-harness-error')) ||
    statuses.some(s => !['SUCCESS','FAILURE','WARNING','INFO','SKIPPED'].includes(s));
  const status = harness ? 'HARNESS_ERROR' : !commandPassed || statuses.includes('FAILURE') ? 'FAILURE' :
    statuses.every(s => s === 'SKIPPED') ? 'SKIPPED' : statuses.includes('WARNING') || statuses.includes('SKIPPED') ? 'WARNING' : 'SUCCESS';
  return {status,checks:checks.length,
    skipped_checks:checks.filter(c=>c.status==='SKIPPED').map(c=>({id:c.id,name:c.name,reason:c.errorMessage})),
    wire_schema:checks.filter(c=>String(c.id).includes('wire-schema')).map(c=>({id:c.id,status:c.status}))};
}

// Optional diagnostics do not change the required pass rate, but incomplete or
// failing diagnostic evidence must still produce a visible non-zero HOLD.
export function diagnosticsNeedHold(results, expectedCount) {
  return results.length !== expectedCount || results.some(r => !['SUCCESS','WARNING'].includes(r.status));
}
