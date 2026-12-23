package br.dev.erick.soldout.architecture;

import static com.tngtech.archunit.lang.SimpleConditionEvent.violated;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.classes;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.methods;
import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.Architectures.layeredArchitecture;

import com.tngtech.archunit.core.domain.JavaClass;
import com.tngtech.archunit.core.domain.JavaMethod;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchCondition;
import com.tngtech.archunit.lang.ArchRule;
import com.tngtech.archunit.lang.ConditionEvents;
import com.tngtech.archunit.lang.syntax.elements.GivenClassesConjunction;
import com.tngtech.archunit.library.GeneralCodingRules;
import java.util.Collection;
import java.util.List;
import java.util.stream.Stream;

/**
 * The folder and layer rules of docs/04-code-standards.md §2. Every service runs all of them in its
 * ArchitectureTest with {@code ArchTests.in(SoldoutArchitectureRules.class)}.
 */
public final class SoldoutArchitectureRules {

    /** The only folders a service may have at its root, each holding every class of its kind. */
    public static final List<String> LAYERS =
            List.of("controller", "listener", "service", "repository", "client", "model", "dto", "config", "exception");

    /** The one layer that may group a family of strategies in a subfolder. */
    public static final String LAYER_WITH_SUBFOLDERS = "service";

    private static final String ROOT = "br.dev.erick.soldout";
    private static final String SPRING_BOOT_APPLICATION =
            "org.springframework.boot.autoconfigure.SpringBootApplication";
    private static final String ENTITY = "jakarta.persistence.Entity";

    private static final String[] INFRASTRUCTURE = {
        "org.springframework.kafka..",
        "org.apache.kafka..",
        "org.springframework.data.redis..",
        "io.lettuce..",
        "org.springframework.jdbc..",
        "java.sql..",
        "org.springframework.web..",
        "org.springframework.http..",
        "jakarta.servlet..",
        "java.net.http..",
        "org.springframework.mail..",
        "jakarta.mail.."
    };

    private SoldoutArchitectureRules() {}

    @ArchTest
    public static final ArchRule R1_EVERY_CLASS_LIVES_IN_A_LAYER_FOLDER = classes()
            .should(liveInALayerFolder())
            .as("R1: every class lives in a layer folder at the service root " + LAYERS
                    + "; only the *Application class lives at the root");

    @ArchTest
    public static final ArchRule R2_SUBFOLDERS_ONLY_INSIDE_SERVICE = classes()
            .should(haveSubfoldersOnlyInsideService())
            .as("R2: subfolders exist only inside service/, one level deep");

    @ArchTest
    public static final ArchRule R3_LAYERS_ONLY_CALL_DOWNWARDS = layeredArchitecture()
            .consideringOnlyDependenciesInLayers()
            .withOptionalLayers(true)
            .layer("Controller")
            .definedBy(layer("controller"))
            .layer("Listener")
            .definedBy(layer("listener"))
            .layer("Service")
            .definedBy(layer("service"))
            .layer("Repository")
            .definedBy(layer("repository"))
            .layer("Client")
            .definedBy(layer("client"))
            .layer("Config")
            .definedBy(layer("config"))
            .whereLayer("Controller")
            .mayNotBeAccessedByAnyLayer()
            .whereLayer("Listener")
            .mayNotBeAccessedByAnyLayer()
            .whereLayer("Service")
            .mayOnlyBeAccessedByLayers("Controller", "Listener", "Config")
            .whereLayer("Repository")
            .mayOnlyBeAccessedByLayers("Service", "Config")
            .whereLayer("Client")
            .mayOnlyBeAccessedByLayers("Service", "Config")
            .as("R3: controller and listener call service; service calls repository and client; nothing calls upwards");

    @ArchTest
    public static final ArchRule R4_MODEL_DEPENDS_ON_NO_OTHER_LAYER = noClasses()
            .that()
            .resideInAPackage(layer("model"))
            .should()
            .dependOnClassesThat()
            .resideInAnyPackage(
                    layer("controller"),
                    layer("listener"),
                    layer("service"),
                    layer("repository"),
                    layer("client"),
                    layer("dto"),
                    layer("config"))
            .allowEmptyShould(true)
            .as("R4: model depends on no other layer except exception");

    @ArchTest
    public static final ArchRule R5_CONTROLLERS_END_WITH_CONTROLLER = endWith("controller", "Controller");

    @ArchTest
    public static final ArchRule R5_LISTENERS_END_WITH_LISTENER = endWith("listener", "Listener");

    @ArchTest
    public static final ArchRule R5_REPOSITORIES_END_WITH_REPOSITORY = endWith("repository", "Repository");

    @ArchTest
    public static final ArchRule R5_CLIENTS_END_WITH_CLIENT = endWith("client", "Client");

    @ArchTest
    public static final ArchRule R5_SERVICES_END_WITH_SERVICE = classes()
            .that()
            .areAnnotatedWith("org.springframework.stereotype.Service")
            .should()
            .haveSimpleNameEndingWith("Service")
            .andShould()
            .resideInAPackage(layer("service"))
            .allowEmptyShould(true)
            .as("R5: @Service classes end with Service and live in service/");

    @ArchTest
    public static final ArchRule R5_CONFIG_ENDS_WITH_CONFIG_OR_PROPERTIES = topLevelClassesIn("config")
            .should()
            .haveSimpleNameEndingWith("Config")
            .orShould()
            .haveSimpleNameEndingWith("Properties")
            .allowEmptyShould(true)
            .as("R5: classes in config/ end with Config or Properties");

    @ArchTest
    public static final ArchRule R5_EXCEPTION_ENDS_WITH_EXCEPTION_OR_HANDLER = topLevelClassesIn("exception")
            .should()
            .haveSimpleNameEndingWith("Exception")
            .orShould()
            .haveSimpleNameEndingWith("Handler")
            .allowEmptyShould(true)
            .as("R5: classes in exception/ end with Exception or Handler");

    @ArchTest
    public static final ArchRule R6_WEB_CONTROLLERS_LIVE_IN_CONTROLLER = classes()
            .that()
            .areAnnotatedWith("org.springframework.web.bind.annotation.RestController")
            .or()
            .areAnnotatedWith("org.springframework.stereotype.Controller")
            .should()
            .resideInAPackage(layer("controller"))
            .allowEmptyShould(true)
            .as("R6: @RestController lives in controller/");

    @ArchTest
    public static final ArchRule R6_KAFKA_LISTENERS_LIVE_IN_LISTENER = methods()
            .that()
            .areAnnotatedWith("org.springframework.kafka.annotation.KafkaListener")
            .should()
            .beDeclaredInClassesThat()
            .resideInAPackage(layer("listener"))
            .allowEmptyShould(true)
            .as("R6: @KafkaListener lives in listener/");

    @ArchTest
    public static final ArchRule R6_ENTITIES_LIVE_IN_MODEL = classes()
            .that()
            .areAnnotatedWith(ENTITY)
            .or()
            .areAnnotatedWith("jakarta.persistence.Embeddable")
            .or()
            .areAnnotatedWith("jakarta.persistence.MappedSuperclass")
            .should()
            .resideInAPackage(layer("model"))
            .allowEmptyShould(true)
            .as("R6: @Entity lives in model/");

    @ArchTest
    public static final ArchRule R6_CONFIGURATION_LIVES_IN_CONFIG = classes()
            .that()
            .areAnnotatedWith("org.springframework.context.annotation.Configuration")
            .or()
            .areAnnotatedWith("org.springframework.boot.context.properties.ConfigurationProperties")
            .should()
            .resideInAPackage(layer("config"))
            .allowEmptyShould(true)
            .as("R6: @Configuration and @ConfigurationProperties live in config/");

    @ArchTest
    public static final ArchRule R6_CONTROLLER_ADVICE_LIVES_IN_EXCEPTION = classes()
            .that()
            .areAnnotatedWith("org.springframework.web.bind.annotation.RestControllerAdvice")
            .or()
            .areAnnotatedWith("org.springframework.web.bind.annotation.ControllerAdvice")
            .should()
            .resideInAPackage(layer("exception"))
            .allowEmptyShould(true)
            .as("R6: @RestControllerAdvice lives in exception/");

    @ArchTest
    public static final ArchRule R6_SPRING_DATA_REPOSITORIES_LIVE_IN_REPOSITORY = classes()
            .that()
            .areAssignableTo("org.springframework.data.repository.Repository")
            .should()
            .resideInAPackage(layer("repository"))
            .allowEmptyShould(true)
            .as("R6: Spring Data repositories live in repository/");

    @ArchTest
    public static final ArchRule R7_DTOS_ARE_RECORDS = classes()
            .that()
            .resideInAPackage(layer("dto"))
            .should()
            .beAssignableTo(Record.class)
            .allowEmptyShould(true)
            .as("R7: dto/ only has records");

    @ArchTest
    public static final ArchRule R8_SERVICES_DO_NOT_KNOW_INFRASTRUCTURE = noClasses()
            .that()
            .resideInAPackage(layer("service"))
            .should()
            .dependOnClassesThat()
            .resideInAnyPackage(INFRASTRUCTURE)
            .allowEmptyShould(true)
            .as(
                    "R8: service/ knows no Kafka, Redis, JDBC, HTTP, SMTP or servlet; that lives in repository/ and client/");

    @ArchTest
    public static final ArchRule R9_CONTROLLERS_NEVER_EXPOSE_ENTITIES = methods()
            .that()
            .areDeclaredInClassesThat()
            .resideInAPackage(layer("controller"))
            .should(notReceiveOrReturnEntities())
            .allowEmptyShould(true)
            .as("R9: controllers never receive or return an entity");

    @ArchTest
    public static final ArchRule R10_CONSTRUCTOR_INJECTION_ONLY =
            GeneralCodingRules.NO_CLASSES_SHOULD_USE_FIELD_INJECTION;

    @ArchTest
    public static final ArchRule R10_NO_STANDARD_STREAMS = GeneralCodingRules.NO_CLASSES_SHOULD_ACCESS_STANDARD_STREAMS;

    @ArchTest
    public static final ArchRule R10_NO_JAVA_UTIL_LOGGING = GeneralCodingRules.NO_CLASSES_SHOULD_USE_JAVA_UTIL_LOGGING;

    @ArchTest
    public static final ArchRule R10_NO_GENERIC_EXCEPTIONS =
            GeneralCodingRules.NO_CLASSES_SHOULD_THROW_GENERIC_EXCEPTIONS;

    private static String layer(String name) {
        return ROOT + ".." + name + "..";
    }

    private static GivenClassesConjunction topLevelClassesIn(String layerName) {
        return classes().that().resideInAPackage(layer(layerName)).and().areTopLevelClasses();
    }

    private static ArchRule endWith(String layerName, String suffix) {
        return topLevelClassesIn(layerName)
                .should()
                .haveSimpleNameEndingWith(suffix)
                .allowEmptyShould(true)
                .as("R5: classes in " + layerName + "/ end with " + suffix);
    }

    private static ArchCondition<JavaClass> liveInALayerFolder() {
        return new ServiceRootCondition("live in a layer folder at the service root") {
            @Override
            void check(JavaClass javaClass, List<String> folders, ConditionEvents events) {
                if (folders.isEmpty()) {
                    if (!topLevelSimpleName(javaClass).endsWith("Application")) {
                        events.add(violated(
                                javaClass,
                                javaClass.getName() + " sits at the service root, where only the *Application lives"));
                    }
                } else if (!LAYERS.contains(folders.getFirst())) {
                    events.add(violated(
                            javaClass,
                            javaClass.getName() + " is in " + folders.getFirst() + "/, which is not a layer folder "
                                    + LAYERS));
                }
            }
        };
    }

    private static ArchCondition<JavaClass> haveSubfoldersOnlyInsideService() {
        return new ServiceRootCondition("have subfolders only inside service/, one level deep") {
            @Override
            void check(JavaClass javaClass, List<String> folders, ConditionEvents events) {
                boolean nestedOutsideService = folders.size() == 2 && !LAYER_WITH_SUBFOLDERS.equals(folders.getFirst());
                if (folders.size() > 2 || nestedOutsideService) {
                    events.add(violated(
                            javaClass,
                            javaClass.getName() + " is in " + String.join("/", folders)
                                    + "/; only service/ may have subfolders, one level deep"));
                }
            }
        };
    }

    private static ArchCondition<JavaMethod> notReceiveOrReturnEntities() {
        return new ArchCondition<>("not receive or return JPA entities") {
            @Override
            public void check(JavaMethod method, ConditionEvents events) {
                Stream.concat(Stream.of(method.getReturnType()), method.getParameterTypes().stream())
                        .flatMap(type -> type.getAllInvolvedRawTypes().stream())
                        .filter(type -> type.isAnnotatedWith(ENTITY))
                        .distinct()
                        .forEach(entity -> events.add(violated(
                                method, method.getFullName() + " exposes the entity " + entity.getSimpleName())));
            }
        };
    }

    private static String topLevelSimpleName(JavaClass javaClass) {
        String name = javaClass.getName();
        int nestedStart = name.indexOf('$');
        String topLevel = nestedStart < 0 ? name : name.substring(0, nestedStart);
        return topLevel.substring(topLevel.lastIndexOf('.') + 1);
    }

    /** Splits a class's package into the folders below the service root (the @SpringBootApplication package). */
    private abstract static class ServiceRootCondition extends ArchCondition<JavaClass> {

        private String serviceRoot = "";

        ServiceRootCondition(String description) {
            super(description);
        }

        @Override
        public void init(Collection<JavaClass> allObjectsToTest) {
            serviceRoot = allObjectsToTest.stream()
                    .filter(javaClass -> javaClass.isAnnotatedWith(SPRING_BOOT_APPLICATION))
                    .map(JavaClass::getPackageName)
                    .findFirst()
                    .orElseThrow(() ->
                            new IllegalStateException("No @SpringBootApplication class among the analyzed classes"));
        }

        @Override
        public final void check(JavaClass javaClass, ConditionEvents events) {
            String packageName = javaClass.getPackageName();
            if (!packageName.equals(serviceRoot) && !packageName.startsWith(serviceRoot + ".")) {
                events.add(violated(javaClass, javaClass.getName() + " is outside the service root " + serviceRoot));
                return;
            }
            String relative = packageName.substring(serviceRoot.length());
            List<String> folders = relative.isEmpty()
                    ? List.of()
                    : List.of(relative.substring(1).split("\\."));
            check(javaClass, folders, events);
        }

        abstract void check(JavaClass javaClass, List<String> folders, ConditionEvents events);
    }
}
