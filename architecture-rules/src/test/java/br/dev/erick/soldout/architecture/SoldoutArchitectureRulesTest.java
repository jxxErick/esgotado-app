package br.dev.erick.soldout.architecture;

import static org.assertj.core.api.Assertions.assertThat;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.lang.ArchRule;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.util.Arrays;
import java.util.List;
import java.util.stream.Stream;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;

class SoldoutArchitectureRulesTest {

    private static final JavaClasses TIDY_SERVICE =
            new ClassFileImporter().importPackages("br.dev.erick.soldout.fixture.good");
    private static final JavaClasses MESSY_SERVICE =
            new ClassFileImporter().importPackages("br.dev.erick.soldout.fixture.bad");

    static Stream<Arguments> everyRule() {
        return Arrays.stream(SoldoutArchitectureRules.class.getFields())
                .filter(field -> Modifier.isStatic(field.getModifiers()))
                .filter(field -> ArchRule.class.isAssignableFrom(field.getType()))
                .map(field -> Arguments.of(field.getName(), ruleIn(field)));
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("everyRule")
    @DisplayName("um serviço arrumado passa em todas as regras")
    void aTidyServicePassesEveryRule(String name, ArchRule rule) {
        assertThat(rule.evaluate(TIDY_SERVICE).getFailureReport().getDetails())
                .as(name)
                .isEmpty();
    }

    @Test
    void r1FlagsAFolderThatIsNotALayer() {
        assertThat(violationsOf(SoldoutArchitectureRules.R1_EVERY_CLASS_LIVES_IN_A_LAYER_FOLDER))
                .anyMatch(violation -> violation.contains("bad.helper.StringHelper is in helper/"));
    }

    @Test
    void r2FlagsSubfoldersOutsideServiceAndTwoLevelsDeep() {
        assertThat(violationsOf(SoldoutArchitectureRules.R2_SUBFOLDERS_ONLY_INSIDE_SERVICE))
                .anyMatch(violation -> violation.contains("AdminController is in controller/admin/"))
                .anyMatch(violation -> violation.contains("TooDeepStrategy is in service/lock/deep/"));
    }

    @Test
    void r3FlagsAControllerThatSkipsTheService() {
        assertThat(violationsOf(SoldoutArchitectureRules.R3_LAYERS_ONLY_CALL_DOWNWARDS))
                .anyMatch(violation -> violation.contains("LeakyController") && violation.contains("TicketRepository"));
    }

    @Test
    void r4FlagsAModelThatKnowsADto() {
        assertThat(violationsOf(SoldoutArchitectureRules.R4_MODEL_DEPENDS_ON_NO_OTHER_LAYER))
                .anyMatch(violation -> violation.contains("bad.model.Ticket") && violation.contains("TicketDto"));
    }

    @Test
    void r5FlagsNamesWithoutTheLayerSuffix() {
        assertThat(violationsOf(SoldoutArchitectureRules.R5_SERVICES_END_WITH_SERVICE))
                .anyMatch(violation -> violation.contains("TicketManager"));
        assertThat(violationsOf(SoldoutArchitectureRules.R5_REPOSITORIES_END_WITH_REPOSITORY))
                .anyMatch(violation -> violation.contains("TicketStore"));
    }

    @Test
    void r6FlagsAnAnnotationInTheWrongFolder() {
        assertThat(violationsOf(SoldoutArchitectureRules.R6_CONFIGURATION_LIVES_IN_CONFIG))
                .anyMatch(violation -> violation.contains("MisplacedConfig"));
    }

    @Test
    void r7FlagsADtoThatIsNotARecord() {
        assertThat(violationsOf(SoldoutArchitectureRules.R7_DTOS_ARE_RECORDS))
                .anyMatch(violation -> violation.contains("TicketDto"));
    }

    @Test
    void r8FlagsAServiceThatTalksToKafkaDirectly() {
        assertThat(violationsOf(SoldoutArchitectureRules.R8_SERVICES_DO_NOT_KNOW_INFRASTRUCTURE))
                .anyMatch(violation -> violation.contains("KafkaTicketService") && violation.contains("KafkaTemplate"));
    }

    @Test
    void r9FlagsAControllerThatReturnsAnEntity() {
        assertThat(violationsOf(SoldoutArchitectureRules.R9_CONTROLLERS_NEVER_EXPOSE_ENTITIES))
                .anyMatch(violation -> violation.contains("LeakyController.find") && violation.contains("Ticket"));
    }

    @Test
    void r10FlagsFieldInjectionStandardStreamsAndGenericExceptions() {
        assertThat(violationsOf(SoldoutArchitectureRules.R10_CONSTRUCTOR_INJECTION_ONLY))
                .anyMatch(violation -> violation.contains("FieldInjectedService"));
        assertThat(violationsOf(SoldoutArchitectureRules.R10_NO_STANDARD_STREAMS))
                .anyMatch(violation -> violation.contains("StringHelper"));
        assertThat(violationsOf(SoldoutArchitectureRules.R10_NO_GENERIC_EXCEPTIONS))
                .anyMatch(violation -> violation.contains("KafkaTicketService"));
    }

    private static List<String> violationsOf(ArchRule rule) {
        return rule.evaluate(MESSY_SERVICE).getFailureReport().getDetails();
    }

    private static ArchRule ruleIn(Field field) {
        try {
            return (ArchRule) field.get(null);
        } catch (IllegalAccessException exception) {
            throw new IllegalStateException("Rule field is not public: " + field.getName(), exception);
        }
    }
}
