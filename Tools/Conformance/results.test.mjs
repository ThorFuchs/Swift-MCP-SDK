// SPDX-License-Identifier: Apache-2.0
import test from 'node:test';
import assert from 'node:assert/strict';
import {matchesScenario, classifyChecks, diagnosticsNeedHold, assessLeg} from './results.mjs';

test('matches full scenario identity before timestamp', () => {
  assert.equal(matchesScenario('auth/iss-supported-2026-12-07T01-00-00-000Z','client','auth/iss-supported'),true);
  assert.equal(matchesScenario('auth/iss-supported-missing-2026-12-07T01-00-00-000Z','client','auth/iss-supported'),false);
  assert.equal(matchesScenario('auth/dpop-nonce-2026-12-07T01-00-00-000Z','client','auth/dpop'),false);
});
test('preserves skipped checks and distinguishes referee harness errors', () => {
  const mixed=classifyChecks([{id:'ok',status:'SUCCESS'},{id:'legacy',status:'SKIPPED',errorMessage:'not applicable'}]);
  assert.equal(mixed.status,'WARNING');assert.equal(mixed.skipped_checks.length,1);
  assert.equal(classifyChecks([{id:'pending',status:'SKIPPED'}]).status,'SKIPPED');
  assert.equal(classifyChecks([{id:'wire-schema-harness-error',status:'WARNING'}]).status,'HARNESS_ERROR');
  assert.equal(classifyChecks([{id:'wire-schema-valid',status:'FAILURE'}]).status,'FAILURE');
  assert.equal(classifyChecks([]).status,'HARNESS_ERROR');
});

test('failing or missing diagnostics produce HOLD without changing the scored set', () => {
  assert.equal(diagnosticsNeedHold([{status:'SUCCESS'},{status:'WARNING'}],2),false);
  assert.equal(diagnosticsNeedHold([{status:'SUCCESS'},{status:'FAILURE'}],2),true);
  assert.equal(diagnosticsNeedHold([{status:'SUCCESS'}],2),true);
});


test('required outcomes do not erase optional or missing results',()=>{
  const rows=[{name:'a',classification:'REQUIRED',status:'WARNING'},
              {name:'b',classification:'NOT_SCORED',status:'FAILURE'}];
  assert.deepEqual(assessLeg({results:rows},1,1),{required:'PASS_WITH_WARNINGS',optional:'HOLD'});
  assert.deepEqual(assessLeg(undefined,1,1),{required:'NOT_RUN',optional:'NOT_RUN'});
  assert.deepEqual(assessLeg({results:[rows[0],rows[0]]},1,1),{required:'HARNESS_ERROR',optional:'HARNESS_ERROR'});
  assert.deepEqual(assessLeg({results:[rows[0]]},1,1),{required:'PASS_WITH_WARNINGS',optional:'HARNESS_ERROR'});
  assert.deepEqual(assessLeg({results:[{...rows[0],status:'FAILURE'},{...rows[1],status:'SUCCESS'}]},1,1),
    {required:'FAILURE',optional:'PASS'});
});
