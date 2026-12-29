// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

// Lists every Android library of the release build with the licences its
// publisher names in the POM, one per line, for tools/check_licences.py:
//
//   cd android
//   ./gradlew -q -I ../tools/list-android-libraries.gradle.kts \
//       :app:listAndroidLibraries -Plibraries=/tmp/libraries.txt
//
// A line is "group:name:version<TAB>licence|licence". A library that names no
// licence, also not in its parent POM, gets an empty second field.

import groovy.namespace.QName
import groovy.util.Node
import groovy.xml.XmlParser

fun Node.children(name: String): List<Node> =
    children().filterIsInstance<Node>().filter {
        val tag = it.name()
        (if (tag is QName) tag.localPart else tag.toString()) == name
    }

fun Project.readPom(id: String): Node {
    val (group, name, version) = id.split(":")
    val result = dependencies.createArtifactResolutionQuery()
        .forModule(group, name, version)
        .withArtifacts(MavenModule::class.java, MavenPomArtifact::class.java)
        .execute()
    val poms = result.resolvedComponents.flatMap { it.getArtifacts(MavenPomArtifact::class.java) }
    // A failed download must not look like a library without a licence.
    val file = poms.filterIsInstance<ResolvedArtifactResult>().firstOrNull()?.file
        ?: throw GradleException(
            "The POM of $id cannot be read.",
            poms.filterIsInstance<UnresolvedArtifactResult>().firstOrNull()?.failure,
        )
    return XmlParser(false, false).parse(file)
}

fun Project.licencesOf(id: String): List<String> {
    var pom = readPom(id)
    repeat(5) {
        val names = pom.children("licenses")
            .flatMap { it.children("license") }
            .flatMap { it.children("name") }
            .map { it.text().trim() }
        if (names.isNotEmpty()) return names
        val parent = pom.children("parent").firstOrNull() ?: return emptyList()
        pom = readPom(
            listOf("groupId", "artifactId", "version")
                .joinToString(":") { parent.children(it).first().text().trim() },
        )
    }
    return emptyList()
}

allprojects {
    if (name == "app") {
        tasks.register("listAndroidLibraries") {
            doLast {
                val lines = project.configurations.getByName("releaseRuntimeClasspath")
                    .incoming.resolutionResult.allComponents
                    .map { it.id }
                    .filterIsInstance<ModuleComponentIdentifier>()
                    .map { "${it.group}:${it.module}:${it.version}" }
                    .distinct().sorted()
                    .map { "$it\t${project.licencesOf(it).joinToString("|")}" }
                project.file(project.property("libraries")!!).writeText(lines.joinToString("\n", postfix = "\n"))
            }
        }
    }
}
