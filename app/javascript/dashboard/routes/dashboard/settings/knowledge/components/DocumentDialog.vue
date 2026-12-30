<script setup>
import { computed, onMounted, ref, useTemplateRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import KnowledgeDocumentsAPI from 'dashboard/api/knowledgeDocuments';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

// Opens as soon as it is rendered.
const props = defineProps({
  type: {
    type: String,
    required: true,
    validator: value => ['website', 'pdf'].includes(value),
  },
});

const emit = defineEmits(['saved', 'close']);

const MAX_FILE_BYTES = 20 * 1024 * 1024;

const { t } = useI18n();
const dialogRef = useTemplateRef('dialogRef');
const fileInputRef = useTemplateRef('fileInputRef');
const url = ref('');
const file = ref(null);
const isSaving = ref(false);

const isWebsite = computed(() => props.type === 'website');
const isTooLarge = computed(() => file.value?.size > MAX_FILE_BYTES);
const isIncomplete = computed(() =>
  isWebsite.value ? !url.value.trim() : !file.value || isTooLarge.value
);

const pageAddress = () => {
  const address = url.value.trim();
  return /^https?:\/\//i.test(address) ? address : `https://${address}`;
};

const save = async () => {
  isSaving.value = true;
  try {
    const { data } = await (isWebsite.value
      ? KnowledgeDocumentsAPI.create({ url: pageAddress() })
      : KnowledgeDocumentsAPI.upload(file.value));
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
    :title="
      t(
        isWebsite
          ? 'KNOWLEDGE.DOCUMENTS.ADD_WEBSITE'
          : 'KNOWLEDGE.DOCUMENTS.ADD_PDF'
      )
    "
    :description="t('KNOWLEDGE.DOCUMENTS.PUBLIC_WARNING')"
    :confirm-button-label="t('KNOWLEDGE.DOCUMENTS.SAVE')"
    :cancel-button-label="t('KNOWLEDGE.FORM.CANCEL')"
    :disable-confirm-button="isIncomplete"
    :is-loading="isSaving"
    @confirm="save"
    @close="emit('close')"
  >
    <Input
      v-if="isWebsite"
      v-model="url"
      :label="t('KNOWLEDGE.DOCUMENTS.URL')"
      :placeholder="t('KNOWLEDGE.DOCUMENTS.URL_PLACEHOLDER')"
      :message="t('KNOWLEDGE.DOCUMENTS.URL_HELP')"
      maxlength="2048"
    />
    <div v-else class="flex flex-col items-start gap-2">
      <input
        ref="fileInputRef"
        type="file"
        accept="application/pdf"
        class="hidden"
        @change="file = $event.target.files[0] ?? null"
      />
      <Button
        type="button"
        size="sm"
        variant="faded"
        color="slate"
        icon="i-lucide-upload"
        :label="file?.name ?? t('KNOWLEDGE.DOCUMENTS.CHOOSE_FILE')"
        class="max-w-full"
        @click="fileInputRef.click()"
      />
      <p
        class="mb-0 text-body-main"
        :class="isTooLarge ? 'text-n-ruby-11' : 'text-n-slate-11'"
      >
        {{
          t(
            isTooLarge
              ? 'KNOWLEDGE.DOCUMENTS.FILE_TOO_LARGE'
              : 'KNOWLEDGE.DOCUMENTS.FILE_HELP'
          )
        }}
      </p>
    </div>
  </Dialog>
</template>
