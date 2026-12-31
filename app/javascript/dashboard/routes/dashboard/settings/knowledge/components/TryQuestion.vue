<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import KnowledgeAnswersAPI from 'dashboard/api/knowledgeAnswers';
import Button from 'dashboard/components-next/button/Button.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';

const MAX_LENGTH = 5000;

const { t } = useI18n();
const { formatMessage } = useMessageFormatter();

const text = ref('');
const result = ref(null);
const isSearching = ref(false);

const noteLink = note => ({
  name: 'inbox_conversation',
  params: { conversation_id: note.conversation_id },
  query: { messageId: note.id },
});

const search = async () => {
  isSearching.value = true;
  try {
    const { data } = await KnowledgeAnswersAPI.search(text.value);
    result.value = data;
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  } finally {
    isSearching.value = false;
  }
};
</script>

<template>
  <form
    class="flex flex-col gap-3 p-4 mb-6 border rounded-xl border-n-weak"
    @submit.prevent="search"
  >
    <TextArea
      v-model="text"
      :label="t('KNOWLEDGE.TRY.TITLE')"
      :placeholder="t('KNOWLEDGE.TRY.PLACEHOLDER')"
      :message="t('KNOWLEDGE.TRY.HELP')"
      :max-length="MAX_LENGTH"
      auto-height
      @update:model-value="result = null"
    />
    <Button
      type="submit"
      size="sm"
      variant="faded"
      color="slate"
      class="self-start"
      :label="t('KNOWLEDGE.TRY.ACTION')"
      :disabled="!text.trim()"
      :is-loading="isSearching"
    />
    <div v-if="result" class="text-sm text-n-slate-11" aria-live="polite">
      <template v-if="result.answer">
        <p class="mb-2">{{ t('KNOWLEDGE.TRY.FOUND') }}</p>
        <div
          v-dompurify-html="formatMessage(result.answer)"
          class="p-3 break-words rounded-lg bg-n-alpha-1 text-n-slate-12"
        />
      </template>
      <p v-else class="mb-0">{{ t('KNOWLEDGE.TRY.NOT_FOUND') }}</p>
      <section v-if="result.notes.length" class="mt-4">
        <h3 class="mb-1 text-sm font-medium text-n-slate-12">
          {{ t('KNOWLEDGE.TRY.NOTES') }}
        </h3>
        <p class="mb-2">{{ t('KNOWLEDGE.TRY.NOTES_HELP') }}</p>
        <ul class="flex flex-col gap-2 p-0 m-0 list-none">
          <li
            v-for="note in result.notes"
            :key="note.id"
            class="p-3 rounded-lg bg-n-solid-amber"
          >
            <div
              v-dompurify-html="formatMessage(note.content)"
              class="break-words line-clamp-4 text-n-slate-12"
            />
            <router-link
              :to="noteLink(note)"
              class="inline-block mt-1 text-n-slate-11 hover:underline"
            >
              {{
                t('KNOWLEDGE.TRY.NOTE_SOURCE', {
                  author: note.author,
                  id: note.conversation_id,
                })
              }}
            </router-link>
          </li>
        </ul>
      </section>
    </div>
  </form>
</template>
