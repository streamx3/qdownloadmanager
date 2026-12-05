# Enabled only by QDM_BUILD_DEB. Keep all Qt files private to this application.
if(NOT QT6_IS_SHARED_LIBS_BUILD)
    message(FATAL_ERROR "Debian packaging requires a shared Qt installation.")
endif()
if(NOT CMAKE_INSTALL_PREFIX STREQUAL "/usr")
    message(FATAL_ERROR "Debian packaging requires CMAKE_INSTALL_PREFIX=/usr.")
endif()
set_target_properties(qdownloadmanager qdm-native-host PROPERTIES
    INSTALL_RPATH "$ORIGIN/../lib"
    INSTALL_RPATH_USE_LINK_PATH FALSE)

# Qt 6.12+ (QTP0008): without NEW, CONTENT is re-evaluated at configure time, so
# \${qml_plugins} becomes empty and the QML plugins' Qt libraries are never bundled.
if(QT_KNOWN_POLICY_QTP0008)
    qt_policy(SET QTP0008 NEW)
endif()
# Newer Qt deploys only the kit's default QPA platform (xcb). Ask for native Wayland
# and the offscreen plugin used by the smoke test; plugins absent from the kit are skipped.
set(qdm_deploy_platforms "")
if(Qt6_VERSION VERSION_GREATER_EQUAL 6.10)
    set(qdm_deploy_platforms "INCLUDE_PLUGINS qxcb qwayland qoffscreen")
endif()
qt_generate_deploy_script(TARGET qdownloadmanager OUTPUT_SCRIPT qdm_deploy_script
    CONTENT "
set(QT_DEPLOY_BIN_DIR lib/qdownloadmanager/bin)
set(QT_DEPLOY_LIB_DIR lib/qdownloadmanager/lib)
set(QT_DEPLOY_PLUGINS_DIR lib/qdownloadmanager/plugins)
set(QT_DEPLOY_QML_DIR lib/qdownloadmanager/qml)
set(QT_DEPLOY_TRANSLATIONS_DIR lib/qdownloadmanager/translations)
qt_deploy_qml_imports(TARGET qdownloadmanager PLUGINS_FOUND qml_plugins)
qt_deploy_runtime_dependencies(
    EXECUTABLE \"$<TARGET_FILE:qdownloadmanager>\"
    ADDITIONAL_EXECUTABLES \"$<TARGET_FILE:qdm-native-host>\"
    ADDITIONAL_MODULES \${qml_plugins}
    ${qdm_deploy_platforms}
    GENERATE_QT_CONF
    POST_INCLUDE_REGEXES \".*/libQt6[^/]*[.]so.*\"
    POST_EXCLUDE_REGEXES \"^/(usr/)?lib(64)?/\"
)
")
install(SCRIPT ${qdm_deploy_script})
install(PROGRAMS packaging/linux/qdownloadmanager DESTINATION bin)
install(FILES packaging/linux/cc.qdownloadmanager.app.desktop DESTINATION share/applications)
foreach(size 16 32 48 64 128 256 512)
    install(FILES assets/icons/qdownloadmanager-${size}.png
        DESTINATION share/icons/hicolor/${size}x${size}/apps RENAME qdownloadmanager.png)
endforeach()
install(FILES assets/icons/qdownloadmanager.svg
    DESTINATION share/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION share/doc/qdownloadmanager)
install(FILES third_party/dr_stein/LICENSE DESTINATION share/doc/qdownloadmanager RENAME LICENSE.dr-stein)
install(FILES docs/linux-packaging.md DESTINATION share/doc/qdownloadmanager)
set(QDM_QT_LICENSE_DIR "" CACHE PATH "Optional license notices for the supplied Qt distribution")
if(QDM_QT_LICENSE_DIR)
    if(NOT IS_DIRECTORY "${QDM_QT_LICENSE_DIR}")
        message(FATAL_ERROR "QDM_QT_LICENSE_DIR is not a directory.")
    endif()
    install(DIRECTORY "${QDM_QT_LICENSE_DIR}/" DESTINATION share/doc/qdownloadmanager/qt-licenses)
endif()

set(QDM_DEB_REVISION "1" CACHE STRING "Debian package revision")
set(QDM_DEB_MAINTAINER "QDownloadManager contributors" CACHE STRING "Debian Maintainer field")
if(NOT QDM_DEB_REVISION MATCHES "^[1-9][0-9]*$")
    message(FATAL_ERROR "QDM_DEB_REVISION must be a positive integer.")
endif()
set(CPACK_GENERATOR DEB)
set(CPACK_PACKAGE_NAME qdownloadmanager)
set(CPACK_PACKAGE_VERSION ${PROJECT_VERSION})
set(CPACK_PACKAGE_CONTACT "${QDM_DEB_MAINTAINER}")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Save browser images to a local folder")
set(CPACK_PACKAGE_DESCRIPTION "Qt desktop image downloader with a Chrome extension and native messaging bridge.")
set(CPACK_PACKAGE_HOMEPAGE_URL "https://github.com/streamx3/qdownloadmanager")
set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
set(CPACK_DEBIAN_PACKAGE_RELEASE "${QDM_DEB_REVISION}")
set(CPACK_DEBIAN_PACKAGE_SECTION net)
set(CPACK_DEBIAN_PACKAGE_PRIORITY optional)
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS_PRIVATE_DIRS "usr/lib/qdownloadmanager/lib")
# OpenSSL is loaded dynamically by Qt's TLS plugin; xdg-open handles folder actions.
set(CPACK_DEBIAN_PACKAGE_DEPENDS "ca-certificates, xdg-utils, libssl3t64 | libssl3, libxcb-cursor0")
include(CPack)
