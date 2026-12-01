import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    projects: [
      {
        test: {
          name: 'shared',
          root: 'packages/shared',
          environment: 'node',
        },
      },
      {
        test: {
          name: 'api',
          root: 'apps/api',
          environment: 'node',
        },
      },
      {
        test: {
          name: 'worker',
          root: 'apps/worker',
          environment: 'node',
        },
      },
      {
        test: {
          name: 'web',
          root: 'apps/web',
          environment: 'node',
        },
      },
    ],
  },
});
