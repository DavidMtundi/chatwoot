<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import WorkflowsAPI from 'dashboard/api/workflows';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import RunLog from './RunLog.vue';

const props = defineProps({
  workflow: { type: Object, required: true },
  options: { type: Object, required: true },
  // Reports incomplete steps on the canvas and returns whether the test can run.
  validate: { type: Function, required: true },
});

const emit = defineEmits(['result']);

const { t } = useI18n();
const conversationId = ref('');
const entries = ref(null);
const isRunning = ref(false);

const runTest = async () => {
  if (!props.validate()) return;

  isRunning.value = true;
  try {
    const { data } = await WorkflowsAPI.test({
      event_name: props.workflow.event_name,
      definition: props.workflow.definition,
      conversation_id: conversationId.value,
    });
    entries.value = data.payload;
    emit('result', data.payload);
  } catch (error) {
    useAlert(
      error.response?.status === 404
        ? t('WORKFLOWS.TEST.NOT_FOUND')
        : parseAPIErrorResponse(error)
    );
  } finally {
    isRunning.value = false;
  }
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <p class="mb-0 text-sm text-n-slate-11">
      {{ t('WORKFLOWS.TEST.HELP') }}
    </p>
    <form class="flex items-end gap-2" @submit.prevent="runTest">
      <Input
        v-model="conversationId"
        type="number"
        min="1"
        class="flex-1"
        :label="t('WORKFLOWS.TEST.CONVERSATION')"
        :placeholder="t('WORKFLOWS.TEST.PLACEHOLDER')"
      />
      <Button
        type="submit"
        :label="t('WORKFLOWS.TEST.RUN')"
        :is-loading="isRunning"
        :disabled="!conversationId || isRunning"
      />
    </form>
    <RunLog v-if="entries" :entries="entries" :options="options" />
  </div>
</template>
