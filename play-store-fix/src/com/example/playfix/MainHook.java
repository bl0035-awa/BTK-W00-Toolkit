package com.example.playfix;

import android.os.Process;

import java.util.Collections;

import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XC_MethodReplacement;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

public class MainHook implements IXposedHookLoadPackage {
    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) throws Throwable {
        String pkg = lpparam.packageName;
        boolean isSystem = "android".equals(pkg) || "system".equals(pkg);
        if (!isSystem
                && !"com.android.vending".equals(pkg)
                && !"com.google.android.gms".equals(pkg)
                && !"com.google.android.gsf".equals(pkg)
                && !"com.google.process.gservices".equals(pkg)) {
            return;
        }
        final ClassLoader cl = lpparam.classLoader;
        XposedBridge.log("PlayFix: loading in " + pkg + "/" + lpparam.processName);

        if (isSystem) {
            try {
                final Class<?> am = XposedHelpers.findClass("android.app.ActivityManager", cl);
                XposedBridge.hookAllMethods(am, "checkUidPermission", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args == null || param.args.length != 2) {
                            return;
                        }
                        if (!(param.args[0] instanceof String) || !(param.args[1] instanceof Integer)) {
                            return;
                        }
                        String permission = (String) param.args[0];
                        int uid = (Integer) param.args[1];
                        int appId = uid % 100000;
                        boolean googleUid = appId == 10271 || appId == 10272;
                        if (googleUid
                                && ("android.permission.INTERACT_ACROSS_USERS".equals(permission)
                                || "android.permission.INTERACT_ACROSS_USERS_FULL".equals(permission))) {
                            param.setResult(0);
                        }
                    }
                });
                XposedBridge.log("PlayFix: system permission hook installed");
            } catch (Throwable t) {
                XposedBridge.log("PlayFix: system hook failed: " + t);
            }
            try {
                Class<?> pmComputer = XposedHelpers.findClass(
                        "com.android.server.pm.PackageManagerService$ComputerEngine", cl);
                XposedBridge.hookAllMethods(pmComputer, "enforceCrossUserPermission", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (hasGoogleUid(param.args)) {
                            param.setResult(null);
                        }
                    }
                });
                XposedBridge.log("PlayFix: package cross-user hook installed");
            } catch (Throwable t) {
                XposedBridge.log("PlayFix: package cross-user hook failed: " + t);
            }
            try {
                Class<?> pms = XposedHelpers.findClass(
                        "com.android.server.pm.permission.PermissionManagerService", cl);
                XC_MethodHook grantInstallPermission = new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (!shouldGrantInstallPermission(param.args)) {
                            return;
                        }
                        if (param.method instanceof java.lang.reflect.Method) {
                            Class<?> returnType = ((java.lang.reflect.Method) param.method).getReturnType();
                            if (returnType == int.class || returnType == Integer.class) {
                                param.setResult(0);
                            } else if (returnType == boolean.class || returnType == Boolean.class) {
                                param.setResult(true);
                            }
                        }
                    }
                };
                XposedBridge.hookAllMethods(pms, "checkPermission", grantInstallPermission);
                XposedBridge.hookAllMethods(pms, "checkUidPermission", grantInstallPermission);
                XposedBridge.hookAllMethods(pms, "checkPackagePermission", grantInstallPermission);
                XposedBridge.log("PlayFix: install permission hook installed");
            } catch (Throwable t) {
                XposedBridge.log("PlayFix: install permission hook failed: " + t);
            }
            return;
        }

        try {
            Class<?> apm = XposedHelpers.findClass("android.app.ApplicationPackageManager", cl);
            XposedBridge.hookAllMethods(apm, "addOnPermissionsChangeListener", new XC_MethodReplacement() {
                @Override
                protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                    return null;
                }
            });
        } catch (Throwable t) {
            XposedBridge.log("PlayFix: permission listener hook failed: " + t);
        }

        try {
            Class<?> backup = XposedHelpers.findClass("android.app.backup.BackupManager", cl);
            replaceWithFalse(backup, "isBackupServiceActive");
            XposedBridge.log("PlayFix: backup service hook installed");
        } catch (Throwable t) {
            XposedBridge.log("PlayFix: backup hook failed: " + t);
        }

        try {
            Class<?> appOps = XposedHelpers.findClass("android.app.AppOpsManager", cl);
            XposedBridge.hookAllMethods(appOps, "startOpNoThrow", new XC_MethodReplacement() {
                @Override
                protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                    return 0;
                }
            });
            XposedBridge.hookAllMethods(appOps, "finishOp", new XC_MethodReplacement() {
                @Override
                protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                    return null;
                }
            });
            XposedBridge.log("PlayFix: appops hook installed");
        } catch (Throwable t) {
            XposedBridge.log("PlayFix: appops hook failed: " + t);
        }

        Class<?> deviceConfig = XposedHelpers.findClass("android.provider.DeviceConfig", cl);
        replaceWithNull(deviceConfig, "enforceReadPermission");
        XposedBridge.hookAllMethods(deviceConfig, "getBoolean", new XC_MethodReplacement() {
            @Override
            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                if (param.args != null && param.args.length >= 3 && param.args[2] instanceof Boolean) {
                    return param.args[2];
                }
                return false;
            }
        });

        final Class<?> userManager = XposedHelpers.findClass("android.os.UserManager", cl);

        XposedBridge.hookAllMethods(userManager, "getUsers", new XC_MethodReplacement() {
            @Override
            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                return new java.util.ArrayList<>();
            }
        });

        XposedBridge.hookAllMethods(userManager, "getUserCount", new XC_MethodReplacement() {
            @Override
            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                return 1;
            }
        });
        replaceWithNull(userManager, "getProfileParent");

        try {
            Class<?> am = XposedHelpers.findClass("android.app.ActivityManager", cl);
            XposedBridge.hookAllMethods(am, "getCurrentUser", new XC_MethodReplacement() {
                @Override
                protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                    return 0;
                }
            });
        } catch (Throwable t) {
            XposedBridge.log("PlayFix: current user hook failed: " + t);
        }

        Class<?> dpm = XposedHelpers.findClass("android.app.admin.DevicePolicyManager", cl);
        replaceWithNull(dpm, "getDeviceOwnerComponentOnAnyUser");
        replaceWithNull(dpm, "getDeviceOwnerComponent");
        replaceWithNull(dpm, "getDeviceOwner");
        replaceWithNull(dpm, "getProfileOwner");
        replaceWithNull(dpm, "getProfileOwnerAsUser");
        replaceWithNull(dpm, "getProfileOwnerName");
        replaceWithNull(dpm, "getProfileOwnerNameAsUser");
        replaceWithNull(dpm, "getDeviceOwnerName");
        replaceWithFalse(dpm, "isDeviceManaged");
        replaceWithFalse(dpm, "isOrganizationOwnedDeviceWithManagedProfile");
    }

    private static boolean shouldGrantInstallPermission(Object[] args) {
        if (args == null) {
            return false;
        }
        boolean installPermission = false;
        boolean googleUid = false;
        for (Object arg : args) {
            if (arg instanceof String) {
                String permission = (String) arg;
                if ("android.permission.INSTALL_PACKAGES".equals(permission)
                        || "android.permission.DELETE_PACKAGES".equals(permission)
                        || "android.permission.REQUEST_INSTALL_PACKAGES".equals(permission)) {
                    installPermission = true;
                }
            } else if (arg instanceof Integer) {
                int value = (Integer) arg;
                if (value == 10271 || value == 10272) {
                    googleUid = true;
                }
            }
        }
        return installPermission && googleUid;
    }

    private static boolean hasGoogleUid(Object[] args) {
        if (args == null) {
            return false;
        }
        for (Object arg : args) {
            if (arg instanceof Integer) {
                int appId = (Integer) arg % 100000;
                if (appId == 10271 || appId == 10272) {
                    return true;
                }
            }
        }
        return false;
    }

    private static void replaceWithNull(Class<?> target, String methodName) {
        XposedBridge.hookAllMethods(target, methodName, new XC_MethodReplacement() {
            @Override
            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                return null;
            }
        });
    }

    private static void replaceWithFalse(Class<?> target, String methodName) {
        XposedBridge.hookAllMethods(target, methodName, new XC_MethodReplacement() {
            @Override
            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                return false;
            }
        });
    }
}
