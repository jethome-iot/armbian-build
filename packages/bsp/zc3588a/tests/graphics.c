#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#define REQUIRE(x) do { if (!(x)) { fprintf(stderr, "failed: %s\n", #x); return 1; } } while (0)
int main(void) {
    EGLDisplay d = eglGetPlatformDisplay(EGL_PLATFORM_SURFACELESS_MESA, NULL, NULL);
    EGLConfig config;
    int count;
    REQUIRE(d && eglInitialize(d,NULL,NULL) && eglBindAPI(EGL_OPENGL_ES_API));
    const int cfg[]={EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_RENDERABLE_TYPE,EGL_OPENGL_ES2_BIT,EGL_RED_SIZE,8,EGL_GREEN_SIZE,8,EGL_BLUE_SIZE,8,EGL_ALPHA_SIZE,8,EGL_NONE};
    REQUIRE(eglChooseConfig(d,cfg,&config,1,&count) && count == 1);
    const int sz[]={EGL_WIDTH,64,EGL_HEIGHT,64,EGL_NONE}, ctx[]={EGL_CONTEXT_CLIENT_VERSION,2,EGL_NONE};
    EGLSurface s=eglCreatePbufferSurface(d,config,sz);
    EGLContext c=eglCreateContext(d,config,NULL,ctx);
    REQUIRE(s && c && eglMakeCurrent(d,s,s,c));
    const char *name=(const char *)glGetString(GL_RENDERER);
    REQUIRE(name); puts(name); REQUIRE(strstr(name,"Mali") && !strstr(name,"llvmpipe"));
    unsigned char px[64*64*4];
    for(int i=0;i<8;i++){
        glClearColor(i&1,(i>>1)&1,(i>>2)&1,1);
        glClear(GL_COLOR_BUFFER_BIT);
        glReadPixels(0,0,64,64,GL_RGBA,GL_UNSIGNED_BYTE,px);
        REQUIRE(!glGetError());
        for(int p=0;p<64*64;p++)for(int k=0;k<4;k++)
            REQUIRE(px[4*p+k]==((k==3 || (i&(1<<k)))?255:0));
    }
    puts("GLES readback PASS");
}
