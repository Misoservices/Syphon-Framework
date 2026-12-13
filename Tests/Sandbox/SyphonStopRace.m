/*
    SyphonStopRace.m
    Syphon sandbox tests

    Stress test for stopping a SyphonMetalServer while frames it published are still completing
    on the GPU. Before the fix in SyphonServerBase this crashed with
    "BUG IN CLIENT OF LIBDISPATCH: Premature release of a locked queue".

    usage: SyphonStopRace [iterations]
    Exit status: 0 on success; a crash ends the process with a signal.
 */

#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <Syphon/Syphon.h>

int main(int argc, const char * argv[])
{
    @autoreleasepool {
        int iterations = argc > 1 ? atoi(argv[1]) : 150;
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> queue = [device newCommandQueue];
        MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                                                               width:64
                                                                                              height:64
                                                                                           mipmapped:NO];
        id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
        for (int i = 0; i < iterations; i++)
        {
            @autoreleasepool {
                // Private servers do not broadcast, so this test does not disturb other Syphon clients
                SyphonMetalServer *server = [[SyphonMetalServer alloc] initWithName:@"SyphonStopRace"
                                                                             device:device
                                                                            options:@{SyphonServerOptionIsPrivate: @YES}];
                for (int frame = 0; frame < 40; frame++)
                {
                    id<MTLCommandBuffer> commandBuffer = [queue commandBuffer];
                    [server publishFrameTexture:texture onCommandBuffer:commandBuffer imageRegion:NSMakeRect(0, 0, 64, 64) flipped:NO];
                    [commandBuffer commit];
                }
                // Stop at a different point of the completions each time
                usleep((useconds_t)((i * 37) % 1500));
                [server stop];
                server = nil;
            }
        }
        [NSThread sleepForTimeInterval:0.5];
        printf("RACE ok iterations=%d\n", iterations);
    }
    return 0;
}
