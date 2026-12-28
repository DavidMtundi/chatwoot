import { FEATURE_FLAGS } from 'dashboard/featureFlags';
import { frontendURL } from 'dashboard/helper/URLHelper';
import SettingsWrapper from '../SettingsWrapper.vue';
import Workflows from './Index.vue';
import WorkflowEditor from './WorkflowEditor.vue';

const meta = {
  featureFlag: FEATURE_FLAGS.AUTOMATIONS,
  permissions: ['administrator'],
};

export default {
  routes: [
    {
      path: frontendURL('accounts/:accountId/settings/workflows'),
      component: SettingsWrapper,
      props: { keepAlive: false },
      children: [
        { path: '', name: 'workflows_list', component: Workflows, meta },
      ],
    },
    {
      path: frontendURL('accounts/:accountId/settings/workflows/new'),
      name: 'workflows_new',
      component: WorkflowEditor,
      meta,
    },
    {
      path: frontendURL('accounts/:accountId/settings/workflows/:workflowId'),
      name: 'workflows_edit',
      component: WorkflowEditor,
      meta,
    },
  ],
};
