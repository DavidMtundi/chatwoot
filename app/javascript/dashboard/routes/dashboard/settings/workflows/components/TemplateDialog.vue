<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import {
  WORKFLOW_TEMPLATES,
  buildTemplateDefinition,
} from 'dashboard/helper/workflowTemplates';
import { areDetailsIncomplete } from 'dashboard/helper/workflowGraph';
import WorkflowsAPI from 'dashboard/api/workflows';
import Button from 'dashboard/components-next/button/Button.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import DetailsSettings from './DetailsSettings.vue';

const LABEL_COLOR = '#F5A623';
const MAX_WORDS_LENGTH = 1000;

const emit = defineEmits(['created', 'customize']);

const { t } = useI18n();
const store = useStore();
const inboxes = useMapGetter('inboxes/getInboxes');
const labels = useMapGetter('labels/getLabels');

const dialogRef = ref(null);
const selected = ref(null);
const inboxIds = ref([]);
const wordList = ref('');
const details = ref([]);
const isSaving = ref(false);

const textOf = (template, field) =>
  t(`WORKFLOWS.TEMPLATES.ITEMS.${template.key}.${field}`);

const message = computed(() =>
  selected.value?.hasMessage ? textOf(selected.value, 'MESSAGE') : ''
);

const note = computed(() =>
  selected.value?.hasNote ? textOf(selected.value, 'NOTE') : ''
);

const words = computed(() =>
  wordList.value
    .split(',')
    .map(word => word.trim())
    .filter(Boolean)
);

const isFilledIn = computed(
  () =>
    inboxIds.value.length > 0 &&
    (!selected.value?.needsDetails ||
      (words.value.length > 0 && !areDetailsIncomplete(details.value)))
);

const inboxesWithoutHours = computed(() =>
  selected.value?.needsBusinessHours
    ? inboxes.value
        .filter(
          inbox =>
            inboxIds.value.includes(inbox.id) && !inbox.working_hours_enabled
        )
        .map(({ name }) => name)
    : []
);

const canTurnOn = computed(
  () => isFilledIn.value && !inboxesWithoutHours.value.length
);

const selectTemplate = template => {
  selected.value = template;
  inboxIds.value = [];
  wordList.value = template?.needsDetails ? textOf(template, 'WORDS') : '';
  details.value = Object.entries(template?.detailExamples || {}).map(
    ([field, value]) => ({ name: textOf(template, field), value })
  );
};

const toggleInbox = id => {
  inboxIds.value = inboxIds.value.includes(id)
    ? inboxIds.value.filter(inboxId => inboxId !== id)
    : [...inboxIds.value, id];
};

const open = () => {
  selectTemplate(null);
  dialogRef.value.open();
};

// The editor and the conversation sidebar only show labels that exist in the account.
const createMissingLabel = async () => {
  const { label } = selected.value;
  if (!label || labels.value.some(({ title }) => title === label)) return;
  await store.dispatch('labels/create', {
    title: label,
    description: '',
    color: LABEL_COLOR,
    show_on_sidebar: true,
  });
};

const createWorkflow = async active => {
  isSaving.value = true;
  try {
    await createMissingLabel();
    const { data } = await WorkflowsAPI.create({
      name: textOf(selected.value, 'NAME'),
      description: textOf(selected.value, 'DESCRIPTION'),
      event_name: selected.value.eventName,
      active,
      definition: buildTemplateDefinition(selected.value, {
        inboxIds: inboxIds.value,
        message: message.value,
        note: note.value,
        words: words.value,
        details: details.value,
      }),
    });
    dialogRef.value.close();
    emit(active ? 'created' : 'customize', data);
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  } finally {
    isSaving.value = false;
  }
};

onMounted(() => {
  store.dispatch('inboxes/get');
  store.dispatch('labels/get');
});

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="2xl"
    overflow-y-auto
    :title="
      selected ? textOf(selected, 'NAME') : t('WORKFLOWS.TEMPLATES.TITLE')
    "
    :description="
      selected
        ? textOf(selected, 'DESCRIPTION')
        : t('WORKFLOWS.TEMPLATES.DESCRIPTION')
    "
  >
    <ul v-if="!selected" class="grid gap-3 m-0 list-none sm:grid-cols-2">
      <li v-for="template in WORKFLOW_TEMPLATES" :key="template.key">
        <button
          type="button"
          class="flex items-start w-full h-full gap-3 p-3 border rounded-lg text-start border-n-weak hover:bg-n-alpha-2"
          @click="selectTemplate(template)"
        >
          <Icon
            :icon="template.icon"
            class="flex-shrink-0 mt-0.5 size-4 text-n-slate-11"
          />
          <span class="flex flex-col min-w-0 gap-1">
            <span class="text-sm font-medium text-n-slate-12">
              {{ textOf(template, 'NAME') }}
            </span>
            <span class="text-sm text-n-slate-11">
              {{ textOf(template, 'DESCRIPTION') }}
            </span>
            <span v-if="template.hasMessage" class="text-xs text-n-amber-11">
              {{ t('WORKFLOWS.TEMPLATES.REPLIES') }}
            </span>
          </span>
        </button>
      </li>
    </ul>

    <div v-else class="flex flex-col gap-5">
      <fieldset class="flex flex-col gap-2 p-0 m-0 border-0">
        <legend class="mb-2 text-sm font-medium text-n-slate-12">
          {{ t('WORKFLOWS.TEMPLATES.INBOXES') }}
        </legend>
        <p v-if="!inboxes.length" class="mb-0 text-sm text-n-slate-11">
          {{ t('WORKFLOWS.TEMPLATES.NO_INBOXES') }}
        </p>
        <div class="flex flex-col gap-2 overflow-y-auto max-h-48">
          <label
            v-for="inbox in inboxes"
            :key="inbox.id"
            class="flex items-center gap-2 mb-0 text-sm cursor-pointer text-n-slate-12"
          >
            <Checkbox
              :model-value="inboxIds.includes(inbox.id)"
              @change="toggleInbox(inbox.id)"
            />
            <span class="truncate">{{ inbox.name }}</span>
            <span v-if="inbox.email" class="truncate text-n-slate-11">
              {{ inbox.email }}
            </span>
          </label>
        </div>
        <p
          v-if="inboxesWithoutHours.length"
          class="mb-0 text-sm text-n-amber-11"
        >
          {{
            t('WORKFLOWS.TEMPLATES.HOURS_MISSING', {
              inboxes: inboxesWithoutHours.join(', '),
            })
          }}
        </p>
      </fieldset>

      <template v-if="selected.needsDetails">
        <div class="flex flex-col gap-2">
          <TextArea
            v-model="wordList"
            :label="t('WORKFLOWS.TEMPLATES.WORDS')"
            :max-length="MAX_WORDS_LENGTH"
            auto-height
          />
          <p class="mb-0 text-xs text-n-slate-11">
            {{ t('WORKFLOWS.TEMPLATES.WORDS_HELP') }}
          </p>
        </div>
        <div class="flex flex-col gap-2">
          <span class="text-sm font-medium text-n-slate-12">
            {{ t('WORKFLOWS.TEMPLATES.DETAILS') }}
          </span>
          <DetailsSettings v-model="details" />
        </div>
      </template>

      <div v-if="message || note" class="flex flex-col gap-2">
        <span class="text-sm font-medium text-n-slate-12">
          {{
            message
              ? t('WORKFLOWS.TEMPLATES.MESSAGE')
              : t('WORKFLOWS.TEMPLATES.NOTE')
          }}
        </span>
        <p
          class="p-3 mb-0 text-sm whitespace-pre-line rounded-lg bg-n-alpha-2 text-n-slate-12"
        >
          {{ message || note }}
        </p>
      </div>
    </div>

    <template #footer>
      <div v-if="selected" class="flex flex-wrap items-center gap-3">
        <Button
          type="button"
          variant="ghost"
          color="slate"
          :label="t('WORKFLOWS.TEMPLATES.BACK')"
          @click="selectTemplate(null)"
        />
        <Button
          type="button"
          class="ms-auto"
          variant="faded"
          color="slate"
          :label="t('WORKFLOWS.TEMPLATES.CUSTOMIZE')"
          :disabled="!isFilledIn || isSaving"
          @click="createWorkflow(false)"
        />
        <Button
          type="button"
          :label="t('WORKFLOWS.TEMPLATES.TURN_ON')"
          :disabled="!canTurnOn || isSaving"
          @click="createWorkflow(true)"
        />
      </div>
      <span v-else />
    </template>
  </Dialog>
</template>
