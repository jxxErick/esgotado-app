package br.dev.erick.soldout.payment;

import br.dev.erick.soldout.architecture.SoldoutArchitectureRules;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.junit.ArchTests;

/** Layer folders at the service root, each with every class of its kind (docs/04-code-standards.md §2). */
@AnalyzeClasses(packagesOf = PaymentServiceApplication.class, importOptions = ImportOption.DoNotIncludeTests.class)
class ArchitectureTest {

    @ArchTest
    static final ArchTests rules = ArchTests.in(SoldoutArchitectureRules.class);
}
