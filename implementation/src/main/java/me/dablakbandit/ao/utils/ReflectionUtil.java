package me.dablakbandit.ao.utils;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.Arrays;

/**
 * Minimal reflection helpers for NMS field injection.
 * setAccessible is enough to read and write private instance fields, including final ones, on Java 21.
 */
public final class ReflectionUtil {

	public static Field setAccessible(Field field) {
		field.setAccessible(true);
		return field;
	}

	public static Field getFirstFieldOfType(Class<?> clazz, Class<?> type) throws ReflectiveOperationException {
		for (Field field : clazz.getDeclaredFields()) {
			if (type.equals(field.getType())) {
				return setAccessible(field);
			}
		}
		throw new NoSuchFieldException("No field of type " + type.getName() + " in " + clazz.getName());
	}

	public static Field getFirstFieldOfTypeSilent(Class<?> clazz, Class<?> type) {
		try {
			return getFirstFieldOfType(clazz, type);
		} catch (Exception e) {
			return null;
		}
	}

	public static Method getMethod(Class<?> clazz, String name, Class<?>... paramTypes) {
		for (Method m : clazz.getDeclaredMethods()) {
			if (m.getName().equals(name) && Arrays.equals(m.getParameterTypes(), paramTypes)) {
				m.setAccessible(true);
				return m;
			}
		}
		for (Method m : clazz.getMethods()) {
			if (m.getName().equals(name) && Arrays.equals(m.getParameterTypes(), paramTypes)) {
				m.setAccessible(true);
				return m;
			}
		}
		return null;
	}
}
