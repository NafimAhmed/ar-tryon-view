package com.nafim.ar_tryon_view.ar;

import android.opengl.GLES20;
import android.opengl.Matrix;
import com.google.ar.core.AugmentedFace;
import java.nio.FloatBuffer;
import java.nio.ShortBuffer;

/** Optional depth-only face mesh, so parts of a GLB behind the face are hidden. */
final class FaceDepthRenderer {
    private int program, position, matrix;
    private final float[] model = new float[16];
    private final float[] mv = new float[16];
    private final float[] mvp = new float[16];

    void createOnGlThread() {
        program = GlUtil.createProgram(
                "attribute vec3 a_Position; uniform mat4 u_Mvp; void main(){ gl_Position = u_Mvp * vec4(a_Position, 1.0); }",
                "precision mediump float; void main(){ gl_FragColor = vec4(0.0); }");
        position = GLES20.glGetAttribLocation(program, "a_Position");
        matrix = GLES20.glGetUniformLocation(program, "u_Mvp");
    }

    void draw(AugmentedFace face, float[] view, float[] projection) {
        FloatBuffer vertices = face.getMeshVertices();
        ShortBuffer indices = face.getMeshTriangleIndices();
        if (vertices.remaining() == 0 || indices.remaining() == 0) return;
        vertices.rewind();
        indices.rewind();
        face.getCenterPose().toMatrix(model, 0);
        Matrix.multiplyMM(mv, 0, view, 0, model, 0);
        Matrix.multiplyMM(mvp, 0, projection, 0, mv, 0);
        GLES20.glUseProgram(program);
        GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, 0);
        GLES20.glBindBuffer(GLES20.GL_ELEMENT_ARRAY_BUFFER, 0);
        GLES20.glEnable(GLES20.GL_DEPTH_TEST);
        GLES20.glDisable(GLES20.GL_CULL_FACE);
        GLES20.glDepthMask(true);
        GLES20.glColorMask(false, false, false, false);
        try {
            GLES20.glUniformMatrix4fv(matrix, 1, false, mvp, 0);
            GLES20.glEnableVertexAttribArray(position);
            GLES20.glVertexAttribPointer(position, 3, GLES20.GL_FLOAT, false, 0, vertices);
            GLES20.glDrawElements(GLES20.GL_TRIANGLES, indices.remaining(), GLES20.GL_UNSIGNED_SHORT, indices);
        } finally {
            GLES20.glDisableVertexAttribArray(position);
            GLES20.glColorMask(true, true, true, true);
        }
    }
}
