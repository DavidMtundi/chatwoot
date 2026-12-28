import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import { frontendURL } from 'dashboard/helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Knowledge from './Index.vue';

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/knowledge'),
      component: SettingsWrapper,
      children: [
        {
          path: '',
          name: 'knowledge_list',
          component: Knowledge,
          meta: {
            featureFlag: FEATURE_FLAGS.AUTOMATIONS,
            permissions: ['administrator'],
          },
        },
      ],
    },
  ],
};
