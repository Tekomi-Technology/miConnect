<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import EtelecomShopAPI from 'dashboard/api/etelecomShop';

import Button from 'dashboard/components-next/button/Button.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';

// Which eTelecom extension each agent's softphone signs in with to call customers of Zalo OA
// inboxes connected through eTelecom. Extensions belong to the account, not to one inbox.
const { t } = useI18n();

const agents = ref([]);
const drafts = ref({});
const savingUserId = ref(null);
const isLoading = ref(false);
const errorMessage = ref('');

const responseError = (error, fallback) =>
  error?.response?.data?.error || fallback;

onMounted(async () => {
  isLoading.value = true;
  try {
    const { data } = await EtelecomShopAPI.getExtensions();
    agents.value = data.payload;
    drafts.value = Object.fromEntries(
      data.payload.map(agent => [agent.user_id, agent.extension_number || ''])
    );
  } catch (error) {
    errorMessage.value = responseError(
      error,
      t('INBOX_MGMT.ETELECOM_EXTENSIONS.LOAD_ERROR')
    );
  } finally {
    isLoading.value = false;
  }
});

const save = async agent => {
  savingUserId.value = agent.user_id;
  try {
    const { data } = await EtelecomShopAPI.updateExtension(
      agent.user_id,
      drafts.value[agent.user_id]
    );
    agent.extension_number = data.extension_number;
    useAlert(t('INBOX_MGMT.ETELECOM_EXTENSIONS.SAVED'));
  } catch (error) {
    useAlert(
      responseError(error, t('INBOX_MGMT.ETELECOM_EXTENSIONS.SAVE_ERROR'))
    );
  } finally {
    savingUserId.value = null;
  }
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <p class="mb-0 text-sm text-n-slate-11">
      {{ $t('INBOX_MGMT.ETELECOM_EXTENSIONS.DESCRIPTION') }}
    </p>
    <Spinner v-if="isLoading" />
    <p v-else-if="errorMessage" class="mb-0 text-sm text-n-ruby-11">
      {{ errorMessage }}
    </p>
    <table v-else class="w-full text-sm">
      <thead>
        <tr class="text-left text-n-slate-11">
          <th class="py-2 font-medium">
            {{ $t('INBOX_MGMT.ETELECOM_EXTENSIONS.AGENT') }}
          </th>
          <th class="py-2 font-medium">
            {{ $t('INBOX_MGMT.ETELECOM_EXTENSIONS.EXTENSION') }}
          </th>
          <th />
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="agent in agents"
          :key="agent.user_id"
          class="border-t border-n-weak"
        >
          <td class="py-2 pe-3">
            <p class="mb-0 text-n-slate-12">{{ agent.name }}</p>
            <p class="mb-0 text-xs text-n-slate-10">{{ agent.email }}</p>
          </td>
          <td class="py-2 pe-3">
            <input
              v-model="drafts[agent.user_id]"
              type="text"
              class="!mb-0"
              :placeholder="$t('INBOX_MGMT.ETELECOM_EXTENSIONS.PLACEHOLDER')"
            />
          </td>
          <td class="py-2 text-right">
            <Button
              sm
              faded
              :is-loading="savingUserId === agent.user_id"
              :disabled="
                (drafts[agent.user_id] || '') === (agent.extension_number || '')
              "
              :label="$t('INBOX_MGMT.ETELECOM_EXTENSIONS.SAVE')"
              @click="save(agent)"
            />
          </td>
        </tr>
      </tbody>
    </table>
  </div>
</template>
