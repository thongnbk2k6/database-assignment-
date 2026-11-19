import { theme } from 'antd';

export const COLORS = {
  primary: '#E71A0F',
  primaryHover: '#B9150C',
  bgMain: '#141414',
  bgSurface: '#262626',
  bgElevated: '#1E1E1E',
  border: '#3A3A3A',
  text: '#F5F5F5',
  textSecondary: '#A3A3A3',
  textDisabled: '#5C5C5C',
  error: '#FF4D4F',
  success: '#52C41A',
  warning: '#FAAD14',
  info: '#3B82F6'
};

export const customTheme = {
  algorithm: theme.darkAlgorithm,
  token: {
    colorPrimary: COLORS.primary,
    colorPrimaryHover: COLORS.primaryHover,
    colorPrimaryActive: COLORS.primaryHover,
    colorBgBase: COLORS.bgMain,
    colorBgLayout: COLORS.bgMain,
    colorBgContainer: COLORS.bgSurface,
    colorBgElevated: COLORS.bgSurface,
    colorBorder: COLORS.border,
    colorBorderSecondary: COLORS.border,
    colorText: COLORS.text,
    colorTextSecondary: COLORS.textSecondary,
    colorTextPlaceholder: COLORS.textSecondary,
    colorTextDescription: COLORS.textSecondary,
    colorTextDisabled: COLORS.textDisabled,
    colorError: COLORS.error,
    colorSuccess: COLORS.success,
    colorWarning: COLORS.warning,
    colorInfo: COLORS.info,
    borderRadius: 6,
    controlHeight: 36,
    fontFamily: "'Be Vietnam Pro', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif",
    fontSize: 14
  },
  components: {
    Layout: {
      siderBg: COLORS.bgSurface,
      headerBg: COLORS.bgSurface,
      bodyBg: COLORS.bgMain
    },
    Table: {
      headerBg: COLORS.bgElevated,
      rowHoverBg: '#2E2E2E',
      borderColor: COLORS.border
    },
    Input: {
      colorBgContainer: COLORS.bgElevated
    },
    Select: {
      colorBgContainer: COLORS.bgElevated
    },
    DatePicker: {
      colorBgContainer: COLORS.bgElevated
    },
    InputNumber: {
      colorBgContainer: COLORS.bgElevated
    },
    Modal: {
      contentBg: COLORS.bgSurface,
      headerBg: COLORS.bgSurface
    },
    Menu: {
      darkItemSelectedBg: COLORS.primary
    }
  }
};
