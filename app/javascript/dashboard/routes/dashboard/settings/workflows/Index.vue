<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { picoSearch } from '@chatwoot/pico-search';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import WorkflowsAPI from 'dashboard/api/workflows';
import Button from 'dashboard/components-next/button/Button.vue';
import HoverActions from 'dashboard/components-next/hover-actions/HoverActions.vue';
import ToggleSwitch from 'dashboard/components-next/switch/Switch.vue';
import {
  BaseTable,
  BaseTableCell,
  BaseTableRow,
} from 'dashboard/components-next/table';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import TemplateDialog from './components/TemplateDialog.vue';

const { t } = useI18n();
const router = useRouter();
const { accountScopedRoute } = useAccount();

const workflows = ref([]);
const isLoading = ref(true);
const searchQuery = ref('');
const workflowToDelete = ref(null);
const templateDialogRef = ref(null);

const visibleWorkflows = computed(() => {
  const query = searchQuery.value.trim();
  return query
    ? picoSearch(workflows.value, query, ['name', 'description'])
    : workflows.value;
});

const headers = computed(() => [
  t('WORKFLOWS.LIST.NAME'),
  t('WORKFLOWS.LIST.ACTIVE'),
  '',
]);

const rowActions = computed(() => [
  { key: 'edit', icon: 'i-woot-edit-pen', label: t('WORKFLOWS.LIST.EDIT') },
  { key: 'clone', icon: 'i-woot-clone', label: t('WORKFLOWS.LIST.CLONE') },
  {
    key: 'delete',
    icon: 'i-woot-bin',
    label: t('WORKFLOWS.LIST.DELETE'),
    danger: true,
  },
]);

const fetchWorkflows = async () => {
  try {
    const { data } = await WorkflowsAPI.get();
    workflows.value = data.payload;
  } catch {
    useAlert(t('WORKFLOWS.API.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const openEditor = workflow =>
  router.push(
    workflow
      ? accountScopedRoute('workflows_edit', { workflowId: workflow.id })
      : accountScopedRoute('workflows_new')
  );

const replaceWorkflow = updated => {
  workflows.value = workflows.value.map(workflow =>
    workflow.id === updated.id ? updated : workflow
  );
};

const toggleWorkflow = async ({ id, active }) => {
  try {
    const { data } = await WorkflowsAPI.update(id, { active: !active });
    replaceWorkflow(data);
    useAlert(
      t(data.active ? 'WORKFLOWS.API.TURNED_ON' : 'WORKFLOWS.API.TURNED_OFF')
    );
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const cloneWorkflow = async ({ id }) => {
  try {
    const { data } = await WorkflowsAPI.clone(id);
    workflows.value = [...workflows.value, data];
    useAlert(t('WORKFLOWS.API.CLONED'));
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const addTemplateWorkflow = workflow => {
  workflows.value = [...workflows.value, workflow];
  useAlert(t('WORKFLOWS.API.TURNED_ON'));
};

const deleteWorkflow = async () => {
  const { id } = workflowToDelete.value;
  workflowToDelete.value = null;
  try {
    await WorkflowsAPI.delete(id);
    workflows.value = workflows.value.filter(workflow => workflow.id !== id);
    useAlert(t('WORKFLOWS.API.DELETED'));
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const onRowAction = (key, workflow) => {
  if (key === 'edit') openEditor(workflow);
  if (key === 'clone') cloneWorkflow(workflow);
  if (key === 'delete') workflowToDelete.value = workflow;
};

onMounted(fetchWorkflows);
</script>

<template>
  <SettingsLayout
    :is-loading="isLoading"
    :loading-message="t('WORKFLOWS.LIST.LOADING')"
    :no-records-found="!workflows.length"
    :no-records-message="t('WORKFLOWS.LIST.EMPTY')"
  >
    <template #header>
      <BaseSettingsHeader
        v-model:search-query="searchQuery"
        :title="t('WORKFLOWS.HEADER')"
        :description="t('WORKFLOWS.DESCRIPTION')"
        :search-placeholder="t('WORKFLOWS.LIST.SEARCH')"
      >
        <template #actions>
          <Button
            :label="t('WORKFLOWS.TEMPLATES.USE')"
            size="sm"
            variant="faded"
            color="slate"
            @click="templateDialogRef.open()"
          />
          <Button
            :label="t('WORKFLOWS.LIST.CREATE')"
            size="sm"
            @click="openEditor()"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <BaseTable
        :headers="headers"
        :items="visibleWorkflows"
        :no-data-message="t('WORKFLOWS.LIST.NO_RESULTS')"
      >
        <template #row="{ items }">
          <BaseTableRow
            v-for="workflow in items"
            :key="workflow.id"
            :item="workflow"
            class="group"
          >
            <BaseTableCell class="w-full max-w-0">
              <button
                type="button"
                class="flex flex-col w-full min-w-0 gap-1 p-0 text-start"
                @click="openEditor(workflow)"
              >
                <span class="w-full truncate text-body-main text-n-slate-12">
                  {{ workflow.name }}
                </span>
                <span class="w-full truncate text-body-main text-n-slate-11">
                  {{
                    t(`WORKFLOWS.EVENTS.${workflow.event_name.toUpperCase()}`)
                  }}
                </span>
              </button>
            </BaseTableCell>
            <BaseTableCell>
              <ToggleSwitch
                :model-value="workflow.active"
                @update:model-value="toggleWorkflow(workflow)"
              />
            </BaseTableCell>
            <BaseTableCell align="end" class="md:min-w-40">
              <HoverActions
                :actions="rowActions"
                @action="key => onRowAction(key, workflow)"
              />
            </BaseTableCell>
          </BaseTableRow>
        </template>
      </BaseTable>
    </template>

    <TemplateDialog
      ref="templateDialogRef"
      @created="addTemplateWorkflow"
      @customize="openEditor"
    />

    <woot-delete-modal
      :show="Boolean(workflowToDelete)"
      :on-close="() => (workflowToDelete = null)"
      :on-confirm="deleteWorkflow"
      :title="t('WORKFLOWS.DELETE.TITLE')"
      :message="t('WORKFLOWS.DELETE.MESSAGE')"
      :message-value="workflowToDelete?.name"
      :confirm-text="t('WORKFLOWS.DELETE.CONFIRM')"
      :reject-text="t('WORKFLOWS.DELETE.CANCEL')"
    />
  </SettingsLayout>
</template>
