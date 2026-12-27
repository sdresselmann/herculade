import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { assertFails, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, getDoc } from 'firebase/firestore';

let environment;

before(async () => {
  environment = await initializeTestEnvironment({
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

after(() => environment.cleanup());

test('an unauthenticated read of user data is denied', async () => {
  const firestore = environment.unauthenticatedContext().firestore();

  await assertFails(getDoc(doc(firestore, 'users/alice')));
});
