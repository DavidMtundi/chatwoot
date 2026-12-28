<script setup>
import { computed, onMounted, reactive, ref, useTemplateRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import KnowledgeAnswersAPI from 'dashboard/api/knowledgeAnswers';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';

// Opens as soon as it is rendered. An answer with an id is edited, any other is added.
const props = defineProps({
  answer: { type: Object, default: () => ({}) },
});

const emit = defineEmits(['saved', 'close']);

const MAX_ANSWER_LENGTH = 10000;
const MAX_VARIATIONS_LENGTH = 5000;

const { t } = useI18n();
const dialogRef = useTemplateRef('dialogRef');
const isSaving = ref(false);
const form = reactive({
  question: props.answer.question ?? '',
  variations: (props.answer.variations ?? []).join('\n'),
  answer: props.answer.answer ?? '',
});

const isIncomplete = computed(
  () => !form.question.trim() || !form.answer.trim()
);

const save = async () => {
  const { id } = props.answer;
  const payload = { ...form, variations: form.variations.split('\n') };
  isSaving.value = true;
  try {
    const { data } = await (id
      ? KnowledgeAnswersAPI.update(id, payload)
      : KnowledgeAnswersAPI.create(payload));
    useAlert(t('KNOWLEDGE.API.SAVED'));
    emit('saved', data);
    dialogRef.value.close();
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  } finally {
    isSaving.value = false;
  }
};

onMounted(() => dialogRef.value.open());
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="2xl"
    overflow-y-auto
    :title="
      t(answer.id ? 'KNOWLEDGE.FORM.EDIT_TITLE' : 'KNOWLEDGE.FORM.ADD_TITLE')
    "
    :confirm-button-label="t('KNOWLEDGE.FORM.SAVE')"
    :cancel-button-label="t('KNOWLEDGE.FORM.CANCEL')"
    :disable-confirm-button="isIncomplete"
    :is-loading="isSaving"
    @confirm="save"
    @close="emit('close')"
  >
    <Input
      v-model="form.question"
      :label="t('KNOWLEDGE.FORM.QUESTION')"
      :placeholder="t('KNOWLEDGE.FORM.QUESTION_PLACEHOLDER')"
      maxlength="255"
    />
    <TextArea
      v-model="form.variations"
      :label="t('KNOWLEDGE.FORM.VARIATIONS')"
      :placeholder="t('KNOWLEDGE.FORM.VARIATIONS_PLACEHOLDER')"
      :max-length="MAX_VARIATIONS_LENGTH"
      auto-height
    />
    <TextArea
      v-model="form.answer"
      :label="t('KNOWLEDGE.FORM.ANSWER')"
      :message="t('KNOWLEDGE.FORM.ANSWER_HELP')"
      :max-length="MAX_ANSWER_LENGTH"
      min-height="8rem"
      max-height="20rem"
      auto-height
    />
  </Dialog>
</template>
