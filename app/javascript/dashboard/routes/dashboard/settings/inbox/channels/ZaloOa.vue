<script setup>
import { ref, computed, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useVuelidate } from '@vuelidate/core';
import { required } from '@vuelidate/validators';
import { useAlert } from 'dashboard/composables';
import ZaloOaChannel from 'dashboard/api/channel/zaloOaChannel';
import EtelecomShopAPI from 'dashboard/api/etelecomShop';
import PageHeader from '../../SettingsSubPageHeader.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';

const ETELECOM_API_HOSTS = {
  production: 'api.etelecom.vn',
  sandbox: 'api-sandbox.etelecom.vn',
  partner: 'api.etelecom.vn',
};

const { t } = useI18n();

const provider = ref('direct');
const appId = ref('');
const appSecret = ref('');
const oaSecretKey = ref('');
const isConnecting = ref(false);

const shop = ref({ configured: false });
const isEditingShop = ref(false);
const shopEnvironment = ref('production');
const shopApiKey = ref('');
const isSavingShop = ref(false);

const rules = {
  appId: { required },
  appSecret: { required },
  oaSecretKey: { required },
};

const v$ = useVuelidate(rules, { appId, appSecret, oaSecretKey });

const isEtelecom = computed(() => provider.value === 'etelecom');
const showShopForm = computed(
  () => !shop.value.configured || isEditingShop.value
);
const etelecomHost = computed(
  () => ETELECOM_API_HOSTS[shop.value.environment || shopEnvironment.value]
);
const isSubmitDisabled = computed(
  () => v$.value.$invalid || (isEtelecom.value && !shop.value.configured)
);

const environmentLabels = computed(() => ({
  production: t(
    'INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.PRODUCTION'
  ),
  sandbox: t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.SANDBOX'),
  partner: t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.PARTNER'),
}));

const errorMessage = (error, fallback) =>
  error?.response?.data?.error || error?.message || fallback;

onMounted(async () => {
  try {
    const { data } = await EtelecomShopAPI.fetch();
    shop.value = data;
    if (data.environment) shopEnvironment.value = data.environment;
  } catch {
    // Only administrators can read the shop; the direct connection still works without it.
  }
});

const saveShop = async () => {
  isSavingShop.value = true;
  try {
    const { data } = await EtelecomShopAPI.save({
      environment: shopEnvironment.value,
      api_key: shopApiKey.value,
    });
    shop.value = data;
    shopApiKey.value = '';
    isEditingShop.value = false;
    useAlert(t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.SAVED'));
  } catch (error) {
    useAlert(
      errorMessage(
        error,
        t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.ERROR')
      )
    );
  } finally {
    isSavingShop.value = false;
  }
};

const connect = async () => {
  v$.value.$touch();
  if (isSubmitDisabled.value) return;

  isConnecting.value = true;
  try {
    const {
      data: { redirect_url: redirectUrl },
    } = await ZaloOaChannel.generateAuthorization({
      app_id: appId.value,
      app_secret: appSecret.value,
      oa_secret_key: oaSecretKey.value,
      provider: provider.value,
    });
    window.location.href = redirectUrl;
  } catch (error) {
    isConnecting.value = false;
    useAlert(
      errorMessage(error, t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.API.ERROR_MESSAGE'))
    );
  }
};
</script>

<template>
  <div class="h-full w-full p-6 col-span-6">
    <PageHeader
      :header-title="$t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.TITLE')"
      :header-content="$t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.DESC')"
    />
    <div class="flex-shrink-0 flex-grow-0">
      <label>
        {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.PROVIDER.LABEL') }}
        <select v-model="provider">
          <option value="direct">
            {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.PROVIDER.DIRECT') }}
          </option>
          <option value="etelecom">
            {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.PROVIDER.ETELECOM') }}
          </option>
        </select>
      </label>
    </div>

    <div
      v-if="isEtelecom"
      class="flex flex-col gap-3 p-4 mb-4 rounded-lg border border-n-weak"
    >
      <h3 class="text-sm font-medium text-n-slate-12">
        {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.TITLE') }}
      </h3>
      <div v-if="!showShopForm" class="flex items-center justify-between gap-3">
        <p class="mb-0 text-sm text-n-slate-11">
          {{
            $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.CONNECTED', {
              name: shop.shop_name || shop.shop_id,
              environment: environmentLabels[shop.environment],
            })
          }}
        </p>
        <NextButton
          faded
          slate
          sm
          :label="$t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.CHANGE')"
          @click="isEditingShop = true"
        />
      </div>
      <form v-else class="flex flex-col" @submit.prevent="saveShop">
        <label>
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.LABEL') }}
          <select v-model="shopEnvironment">
            <option value="production">
              {{
                $t(
                  'INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.PRODUCTION'
                )
              }}
            </option>
            <option value="sandbox">
              {{
                $t(
                  'INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.SANDBOX'
                )
              }}
            </option>
            <option value="partner">
              {{
                $t(
                  'INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.ENVIRONMENT.PARTNER'
                )
              }}
            </option>
          </select>
        </label>
        <label>
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.API_KEY') }}
          <input
            v-model="shopApiKey"
            type="password"
            autocomplete="off"
            :placeholder="
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.API_KEY')
            "
          />
        </label>
        <div>
          <NextButton
            type="submit"
            blue
            sm
            :is-loading="isSavingShop"
            :disabled="!shopApiKey"
            :label="$t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.SHOP.SAVE')"
          />
        </div>
      </form>

      <div class="text-sm text-n-slate-11">
        <p class="mb-1">
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.STEPS.INTRO') }}
        </p>
        <ol class="ps-5 mb-0 list-decimal">
          <li>
            {{
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.STEPS.DOMAIN', {
                host: etelecomHost,
              })
            }}
          </li>
          <li>
            {{
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.STEPS.WEBHOOK', {
                url: `https://${etelecomHost}/v1/zalo/Callback`,
              })
            }}
          </li>
          <li>
            {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.STEPS.EVENTS') }}
          </li>
          <li>
            {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.ETELECOM.STEPS.SHARE') }}
          </li>
        </ol>
      </div>
    </div>

    <form class="flex flex-wrap flex-col mx-0" @submit.prevent="connect">
      <div class="flex-shrink-0 flex-grow-0">
        <label :class="{ error: v$.appId.$error }">
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.APP_ID.LABEL') }}
          <input
            v-model="appId"
            type="text"
            :placeholder="
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.APP_ID.PLACEHOLDER')
            "
            @blur="v$.appId.$touch"
          />
        </label>
      </div>
      <div class="flex-shrink-0 flex-grow-0">
        <label :class="{ error: v$.appSecret.$error }">
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.APP_SECRET.LABEL') }}
          <input
            v-model="appSecret"
            type="password"
            :placeholder="
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.APP_SECRET.PLACEHOLDER')
            "
            @blur="v$.appSecret.$touch"
          />
        </label>
      </div>
      <div class="flex-shrink-0 flex-grow-0">
        <label :class="{ error: v$.oaSecretKey.$error }">
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.OA_SECRET_KEY.LABEL') }}
          <input
            v-model="oaSecretKey"
            type="password"
            :placeholder="
              $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.OA_SECRET_KEY.PLACEHOLDER')
            "
            @blur="v$.oaSecretKey.$touch"
          />
        </label>
        <p class="help-text">
          {{ $t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.OA_SECRET_KEY.SUBTITLE') }}
        </p>
      </div>
      <div class="w-full mt-4">
        <NextButton
          :is-loading="isConnecting"
          :disabled="isSubmitDisabled"
          type="submit"
          solid
          blue
          :label="$t('INBOX_MGMT.ADD.ZALO_OA_CHANNEL.SUBMIT_BUTTON')"
        />
      </div>
    </form>
  </div>
</template>
