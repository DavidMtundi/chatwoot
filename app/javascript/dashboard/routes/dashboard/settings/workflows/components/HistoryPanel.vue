<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import { messageStamp } from 'shared/helpers/timeHelper';
import WorkflowsAPI from 'dashboard/api/workflows';
import Button from 'dashboard/components-next/button/Button.vue';
import RunLog from './RunLog.vue';

const props = defineProps({
  workflowId: { type: Number, required: true },
  options: { type: Object, required: true },
});

const emit = defineEmits(['result']);

const { t } = useI18n();
const { accountScopedRoute } = useAccount();
const runs = ref([]);
const total = ref(0);
const page = ref(0);
const isLoading = ref(false);
const openRunId = ref(null);

const hasMore = computed(() => runs.value.length < total.value);

const loadMore = async () => {
  isLoading.value = true;
  try {
    const { data } = await WorkflowsAPI.runs(props.workflowId, page.value + 1);
    page.value += 1;
    runs.value = [...runs.value, ...data.payload];
    total.value = data.meta.total_count;
  } catch {
    useAlert(t('WORKFLOWS.HISTORY.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const toggleRun = run => {
  const isOpen = openRunId.value === run.id;
  openRunId.value = isOpen ? null : run.id;
  emit('result', isOpen ? [] : run.log);
};

onMounted(loadMore);
</script>

<template>
  <div class="flex flex-col gap-3">
    <p v-if="!isLoading && !runs.length" class="mb-0 text-sm text-n-slate-11">
      {{ t('WORKFLOWS.HISTORY.EMPTY') }}
    </p>
    <div
      v-for="run in runs"
      :key="run.id"
      class="flex flex-col gap-3 p-3 rounded-xl outline outline-1 outline-n-weak"
    >
      <button
        type="button"
        class="flex items-center justify-between gap-2 p-0 text-sm text-start"
        :aria-expanded="openRunId === run.id"
        @click="toggleRun(run)"
      >
        <span class="text-n-slate-12">
          {{ messageStamp(run.created_at, 'LLL d, h:mm a') }}
        </span>
        <span
          :class="
            run.status === 'failed' ? 'text-n-ruby-11' : 'text-n-slate-11'
          "
        >
          {{ t(`WORKFLOWS.STATUSES.${run.status.toUpperCase()}`) }}
        </span>
      </button>
      <template v-if="openRunId === run.id">
        <router-link
          class="text-sm text-n-blue-11"
          :to="
            accountScopedRoute('inbox_conversation', {
              conversation_id: run.conversation_id,
            })
          "
        >
          {{ t('WORKFLOWS.HISTORY.CONVERSATION', { id: run.conversation_id }) }}
        </router-link>
        <RunLog :entries="run.log" :options="options" />
      </template>
    </div>
    <Button
      v-if="hasMore"
      slate
      faded
      sm
      :label="t('WORKFLOWS.HISTORY.MORE')"
      :is-loading="isLoading"
      @click="loadMore"
    />
  </div>
</template>
