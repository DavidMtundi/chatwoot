<script setup>
import { computed, onMounted, ref, useTemplateRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { onBeforeRouteLeave, useRoute, useRouter } from 'vue-router';
import { useEventListener } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import { useWorkflowOptions } from 'dashboard/composables/useWorkflowOptions';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import WorkflowsAPI from 'dashboard/api/workflows';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import ToggleSwitch from 'dashboard/components-next/switch/Switch.vue';
import { provideDropdownTeleport } from 'dashboard/components-next/dropdown-menu/base/provider';
import {
  addStep,
  emptyDefinition,
  findStep,
  isIncomplete,
  removeStep,
  updateStep,
  withSupportedConditions,
} from 'dashboard/helper/workflowGraph';
import WorkflowCanvas from './components/WorkflowCanvas.vue';
import StepSettings from './components/StepSettings.vue';
import TestPanel from './components/TestPanel.vue';
import HistoryPanel from './components/HistoryPanel.vue';
import { TRIGGER_ID, WORKFLOW_EVENTS } from './constants';

const PANELS = { STEP: 'STEP', TEST: 'TEST', HISTORY: 'HISTORY' };

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const { accountScopedRoute } = useAccount();

provideDropdownTeleport();

const workflow = ref({
  name: '',
  event_name: WORKFLOW_EVENTS[0],
  active: false,
  definition: emptyDefinition(),
});
const savedState = ref('');
const isLoading = ref(true);
const isSaving = ref(false);
const activePanel = ref(null);
const selectedId = ref(null);
const outcomes = ref({});
const leaveDialog = useTemplateRef('leaveDialog');
const stepSettings = useTemplateRef('stepSettings');

const eventName = computed(() => workflow.value.event_name);
const options = useWorkflowOptions(eventName);

const eventLabel = name => t(`WORKFLOWS.EVENTS.${name.toUpperCase()}`);
const isDirty = computed(
  () => !isLoading.value && JSON.stringify(workflow.value) !== savedState.value
);
const selectedStep = computed(() =>
  findStep(workflow.value.definition, selectedId.value)
);
const panelTitle = computed(() => {
  if (activePanel.value !== PANELS.STEP) {
    return t(`WORKFLOWS.PANELS.${activePanel.value}`);
  }
  return selectedStep.value
    ? options.stepTitle(selectedStep.value)
    : t('WORKFLOWS.PANELS.TRIGGER');
});

const markSaved = () => {
  savedState.value = JSON.stringify(workflow.value);
};

const dropUnsupportedConditions = () => {
  workflow.value.definition = withSupportedConditions(
    workflow.value.definition,
    options.attributeKeys.value,
    eventName.value
  );
};

const openPanel = panel => {
  outcomes.value = {};
  if (panel !== PANELS.STEP) selectedId.value = null;
  activePanel.value = panel;
};

const closePanel = () => {
  openPanel(null);
};

const selectStep = id => {
  openPanel(PANELS.STEP);
  selectedId.value = id;
};

const onAddStep = ({ source, type }) => {
  const { definition, step } = addStep(workflow.value.definition, source, {
    type,
    eventName: eventName.value,
  });
  workflow.value.definition = definition;
  selectStep(step.id);
};

const onUpdateStep = changes => {
  workflow.value.definition = updateStep(
    workflow.value.definition,
    selectedId.value,
    changes
  );
};

const onRemoveStep = () => {
  workflow.value.definition = removeStep(
    workflow.value.definition,
    selectedId.value
  );
  closePanel();
};

const showOutcomes = log => {
  outcomes.value = Object.fromEntries(
    log.map(({ step_id: id, outcome }) => [id, outcome])
  );
};

const validateSteps = () => {
  const { start, steps } = workflow.value.definition;
  if (!start) {
    useAlert(t('WORKFLOWS.VALIDATION.NO_STEPS'));
    return false;
  }
  const incomplete = steps.find(step =>
    isIncomplete(step, options.actionTypes.value)
  );
  if (incomplete) {
    selectStep(incomplete.id);
    stepSettings.value?.showErrors();
    useAlert(t('WORKFLOWS.VALIDATION.INCOMPLETE'));
  }
  return !incomplete;
};

const save = async () => {
  if (!workflow.value.name.trim()) {
    useAlert(t('WORKFLOWS.VALIDATION.NAME'));
    return;
  }
  if (!validateSteps()) return;

  isSaving.value = true;
  const { id, ...payload } = workflow.value;
  try {
    const { data } = await (id
      ? WorkflowsAPI.update(id, payload)
      : WorkflowsAPI.create(payload));
    workflow.value.id = data.id;
    markSaved();
    useAlert(t('WORKFLOWS.API.SAVED'));
    if (!id) {
      router.replace(
        accountScopedRoute('workflows_edit', { workflowId: data.id })
      );
    }
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  } finally {
    isSaving.value = false;
  }
};

const goToList = () => router.push(accountScopedRoute('workflows_list'));

onMounted(async () => {
  try {
    await options.loadOptions();
    if (route.params.workflowId) {
      const { data } = await WorkflowsAPI.show(route.params.workflowId);
      const { id, name, event_name: event, active, definition } = data;
      workflow.value = { id, name, event_name: event, active, definition };
    }
    markSaved();
    dropUnsupportedConditions();
    isLoading.value = false;
  } catch {
    useAlert(t('WORKFLOWS.API.LOAD_ERROR'));
    goToList();
  }
});

onBeforeRouteLeave(() => {
  if (!isDirty.value) return true;
  return leaveDialog.value.showConfirmation();
});

// Refreshing or closing the tab skips the router, so the browser has to ask instead.
useEventListener(window, 'beforeunload', event => {
  if (isDirty.value) event.preventDefault();
});
</script>

<template>
  <div class="flex flex-col w-full h-full min-w-0 bg-n-surface-1">
    <header
      class="flex flex-wrap items-center gap-3 px-4 py-3 border-b border-n-weak"
    >
      <Button
        ghost
        slate
        sm
        icon="i-lucide-arrow-left"
        class="rtl:rotate-180"
        :aria-label="t('WORKFLOWS.EDITOR.BACK')"
        @click="goToList"
      />
      <Input
        v-model="workflow.name"
        size="sm"
        class="w-64"
        maxlength="255"
        :placeholder="t('WORKFLOWS.EDITOR.NAME_PLACEHOLDER')"
      />
      <label class="flex items-center gap-2 mb-0 text-sm text-n-slate-11">
        <ToggleSwitch v-model="workflow.active" />
        {{ t('WORKFLOWS.LIST.ACTIVE') }}
      </label>
      <div class="flex items-center gap-2 ms-auto">
        <Button
          slate
          faded
          sm
          icon="i-lucide-flask-conical"
          :label="t('WORKFLOWS.PANELS.TEST')"
          @click="openPanel(PANELS.TEST)"
        />
        <Button
          v-if="workflow.id"
          slate
          faded
          sm
          icon="i-lucide-history"
          :label="t('WORKFLOWS.PANELS.HISTORY')"
          @click="openPanel(PANELS.HISTORY)"
        />
        <Button
          sm
          :label="t('WORKFLOWS.EDITOR.SAVE')"
          :is-loading="isSaving"
          :disabled="isSaving || !isDirty"
          @click="save"
        />
      </div>
    </header>

    <woot-loading-state
      v-if="isLoading"
      :message="t('WORKFLOWS.LIST.LOADING')"
    />
    <div v-else class="flex flex-1 min-h-0">
      <WorkflowCanvas
        v-model="workflow.definition"
        :options="options"
        :trigger-label="eventLabel(eventName)"
        :selected-id="selectedId"
        :outcomes="outcomes"
        @select="selectStep"
        @add="onAddStep"
        @rejected="useAlert(t('WORKFLOWS.VALIDATION.LOOP'))"
      />
      <aside
        v-if="activePanel"
        class="flex flex-col w-96 max-w-full overflow-y-auto border-s border-n-weak bg-n-solid-1 shrink-0"
      >
        <div
          class="flex items-center justify-between px-4 py-3 border-b border-n-weak"
        >
          <h3 class="mb-0 text-base font-medium text-n-slate-12">
            {{ panelTitle }}
          </h3>
          <Button
            ghost
            slate
            sm
            icon="i-lucide-x"
            :aria-label="t('GENERAL.CLOSE')"
            @click="closePanel"
          />
        </div>
        <div class="p-4">
          <template v-if="activePanel === PANELS.STEP">
            <label v-if="selectedId === TRIGGER_ID">
              {{ t('WORKFLOWS.EDITOR.TRIGGER_LABEL') }}
              <select
                v-model="workflow.event_name"
                class="mt-1"
                @change="dropUnsupportedConditions"
              >
                <option
                  v-for="event in WORKFLOW_EVENTS"
                  :key="event"
                  :value="event"
                >
                  {{ eventLabel(event) }}
                </option>
              </select>
            </label>
            <StepSettings
              v-else-if="selectedStep"
              ref="stepSettings"
              :key="selectedId"
              :step="selectedStep"
              :event-name="eventName"
              :options="options"
              @update="onUpdateStep"
              @remove="onRemoveStep"
            />
          </template>
          <TestPanel
            v-else-if="activePanel === PANELS.TEST"
            :workflow="workflow"
            :options="options"
            :validate="validateSteps"
            @result="showOutcomes"
          />
          <HistoryPanel
            v-else
            :workflow-id="workflow.id"
            :options="options"
            @result="showOutcomes"
          />
        </div>
      </aside>
    </div>
    <woot-confirm-modal
      ref="leaveDialog"
      :title="t('WORKFLOWS.LEAVE.TITLE')"
      :description="t('WORKFLOWS.LEAVE.DESCRIPTION')"
      :confirm-label="t('WORKFLOWS.LEAVE.CONFIRM')"
      :cancel-label="t('WORKFLOWS.LEAVE.CANCEL')"
    />
  </div>
</template>
